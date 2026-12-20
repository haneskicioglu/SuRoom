import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../theme_controller.dart';
import '../providers/location_provider.dart';
import '../providers/room_provider.dart';
import '../models/room.dart';
import '../providers/user_provider.dart';

import 'dart:io';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';

bool get _d => ThemeController.isDark.value;

List<int> _apiFloors = [];

class VerticalImagePager extends StatelessWidget {
  final List<String> imagePaths;

  const VerticalImagePager({super.key, required this.imagePaths});

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: imagePaths.length,
      itemBuilder: (context, index) {
        return Center(child: Image.asset(imagePaths[index]));
      },
    );
  }
}

class BuildingMap extends StatefulWidget {
  const BuildingMap({super.key});

  @override
  State<BuildingMap> createState() => _BuildingMapState();
}

class _BuildingMapState extends State<BuildingMap> {
  final _viewer = TransformationController();
  double _zoom = 1.0;

  String _building = 'Unknown';
  bool _loaded = false;
  int _floor = 0;
  List<Room> _rooms = [];
  List<List<double>> _buildingCorners = [];

  double? _userLat;
  double? _userLon;
  double? _userAccuracy;
  double _buildingWidthMeters = 70.0;
  late final LocationProvider _locationProvider;
  late final Object _locationRequest;
  late final RoomProvider _roomProvider;


  static const double _androidLevel0 = 177.5;
  static final double _level0Altitude = _androidLevel0 - (Platform.isIOS ? 37 : 0);
  static const double _metersPerFloor = 5.0;
  int? _buildingLevel;
  double? _userAlt;
  double? _anchorAlt;
  bool _didInitialFloor = false;
  late final UserProvider _userProvider;

  @override
  void initState() {
    super.initState();
    _locationProvider = context.read<LocationProvider>();
    _locationProvider.addListener(_onLocationChanged);
    _locationRequest = _locationProvider.acquireForegroundTracking();
    _roomProvider = context.read<RoomProvider>();
    _roomProvider.addListener(_onRoomsChanged);
    _userProvider = context.read<UserProvider>();
    final initialPos = _locationProvider.position;
    if (initialPos != null && initialPos.altitude != 0) {
      _userAlt = initialPos.altitude;
    }
  }

  void _onRoomsChanged() {
    if (!mounted || !_roomProvider.loaded || _roomProvider.loading) return;
    _applyRooms(_roomProvider.rooms);
  }

  void _onLocationChanged() {
    final pos = _locationProvider.position;
    if (!mounted) return;

    if (pos == null) {
      setState(() {
        _userLat = null;
        _userLon = null;
        _userAccuracy = null;
        _userAlt = null;
        _anchorAlt = null;
      });
      return;
    }

    // Ignore shaky readings (> 25m): keep the dot still, just expand the ring.
    if (pos.accuracy > 25 && _userLat != null) {
      setState(() => _userAccuracy = pos.accuracy);
      return;
    }

    setState(() {
      if (_userLat == null || _userLon == null) {
        _userLat = pos.latitude;
        _userLon = pos.longitude;
        _userAccuracy = pos.accuracy;
      } else {
        final weight = pos.accuracy <= 10 ? 0.5 : 0.25;
        _userLat = _userLat! * (1 - weight) + pos.latitude * weight;
        _userLon = _userLon! * (1 - weight) + pos.longitude * weight;
        _userAccuracy = (_userAccuracy ?? pos.accuracy) * 0.7 + pos.accuracy * 0.3;
        final goodAlt = pos.altitude != 0 && (pos.altitudeAccuracy <= 0 || pos.altitudeAccuracy <= 15);
        if (goodAlt) {
          _userAlt = _userAlt == null
              ? pos.altitude
              : _userAlt! * 0.75 + pos.altitude * 0.25;
          _applyElevationFloor();
        }
      }
    });
  }

  @override
  void dispose() {
    _locationProvider.removeListener(_onLocationChanged);
    _locationProvider.releaseForegroundTracking(_locationRequest);
    _roomProvider.removeListener(_onRoomsChanged);
    _viewer.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    _building = args?['building'] ?? 'Unknown';
    _loadBuilding();
    _loadRooms();
  }

  Future<void> _loadBuilding() async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(
        Uri.parse('https://suroom.youcantdrop.com/api/buildings'),
      );
      final res = await req.close();
      if (res.statusCode != 200) return;

      final body = await res.transform(utf8.decoder).join();
      final list = jsonDecode(body) as List;
      final match = list
          .cast<Map<String, dynamic>>()
          .where((b) => b['building'] == _building)
          .firstOrNull;
      if (match == null || !mounted) return;
      final loc = match['location'] as Map<String, dynamic>?;
      final level = (loc?['level'] as num?)?.toInt();
      final corners =
          (loc?['corners'] as List?)
              ?.map((c) => [(c[0] as num).toDouble(), (c[1] as num).toDouble()])
              .toList() ??
          [];
      final floors =
          (loc?['existingFloors'] as List?)
              ?.map((f) => (f as num).toInt())
              .toList() ??
          [];

      setState(() {
        if (corners.length == 4) {
          _buildingCorners = corners;
          final tl = corners[0], tr = corners[1];
          _buildingWidthMeters = Geolocator.distanceBetween(
            tl[0],
            tl[1],
            tr[0],
            tr[1],
          );
        }
        _apiFloors = floors;
        _buildingLevel = level;
        final allFloors = _availableFloors;
        if (allFloors.isNotEmpty && !allFloors.contains(_floor)) {
          _floor = allFloors.contains(0) ? 0 : allFloors.first;
        }
        _applyElevationFloor();
      });
    } catch (_) {
      // Falls back to room data if offline
    } finally {
      client.close();
    }
  }

  void _applyElevationFloor() {
    if (!_userProvider.setting('detectElevationChanges')) return;
    if (_userAlt == null || _buildingLevel == null) return;

    final floors = _availableFloors;
    if (floors.isEmpty) return;

    final estFloor =
        ((_userAlt! - _level0Altitude) / _metersPerFloor - _buildingLevel!)
            .round();

    // Do nothing if above the top floor or below the lowest floor
    if (estFloor < floors.first || estFloor > floors.last) return;

    // Set starting floor once
    if (!_didInitialFloor) {
      _didInitialFloor = true;
      _anchorAlt = _userAlt;
      if (floors.contains(estFloor)) _floor = estFloor;
      return;
    }

    // Wait for a ~4m change before stepping up or down a floor
    final diff = _userAlt! - (_anchorAlt ?? _userAlt!);
    if (diff.abs() < 4.0) return;

    final nextFloor = _floor + (diff / _metersPerFloor).round();
    if (nextFloor < floors.first ||
        nextFloor > floors.last ||
        !floors.contains(nextFloor)) {
      return;
    }

    _floor = nextFloor;
    _anchorAlt = _userAlt;
  }

  Future<void> _loadRooms() async {
    if (!_roomProvider.loaded || _roomProvider.loading) {
      await _roomProvider.load();
      return;
    }
    _applyRooms(_roomProvider.rooms);
  }

  void _applyRooms(List<Room> all) {
    final filtered = all
        .where((r) => r.building == _building && (r.uv?.isNotEmpty ?? false))
        .toList();
    final withCorners = filtered.where((r) => r.buildingCorners?.length == 4);

    setState(() {
      _rooms = filtered;
      if (_buildingCorners.isEmpty && withCorners.isNotEmpty) {
        _buildingCorners = withCorners.first.buildingCorners ?? [];
        final tl = _buildingCorners[0], tr = _buildingCorners[1];
        _buildingWidthMeters = Geolocator.distanceBetween(
          tl[0],
          tl[1],
          tr[0],
          tr[1],
        );
      }
      final floors = _availableFloors;
      if (floors.isNotEmpty && !floors.contains(_floor)) {
        _floor = floors.first;
      }
    });
  }

  List<int> get _availableFloors =>
      {..._apiFloors, ..._rooms.expand((r) => r.floors ?? <int>[])}.toList()
        ..sort();

  String _floorLabel(int f) => f == 0 ? 'G' : (f == -1 ? 'L' : '$f');

  String _floorFile(int f) => f == -1 ? 'L' : '$f';

  Path _roomPath(List<List<double>> uv, Size size) {
    final path = Path()..moveTo(uv[0][0] * size.width, uv[0][1] * size.height);
    for (int i = 1; i < uv.length; i++) {
      path.lineTo(uv[i][0] * size.width, uv[i][1] * size.height);
    }
    return path..close();
  }

  ({double u, double v})? _userUV() {
    if (_userLat == null || _userLon == null || _buildingCorners.length < 4)
      return null;
    final tl = _buildingCorners[0], tr = _buildingCorners[1];
    final bl = _buildingCorners[2], br = _buildingCorners[3];

    final cLat = (tl[0] + tr[0] + bl[0] + br[0]) / 4;
    final cLon = (tl[1] + tr[1] + bl[1] + br[1]) / 4;
    final uLat = ((tr[0] - tl[0]) + (br[0] - bl[0])) / 2;
    final uLon = ((tr[1] - tl[1]) + (br[1] - bl[1])) / 2;
    final vLat = ((bl[0] - tl[0]) + (br[0] - tr[0])) / 2;
    final vLon = ((bl[1] - tl[1]) + (br[1] - tr[1])) / 2;

    final scale = uLat * vLon - uLon * vLat;
    if (scale == 0) return null;

    final dLat = _userLat! - cLat;
    final dLon = _userLon! - cLon;
    return (
      u: 0.5 + (dLat * vLon - dLon * vLat) / scale,
      v: 0.5 + (uLat * dLon - uLon * dLat) / scale,
    );
  }

  void _onRoomTap(Room room) {
    Navigator.pushNamed(context, '/room_details', arguments: {'room': room});
  }

  @override
  Widget build(BuildContext context) {
    final floorRooms = _rooms
        .where((r) => r.floors?.contains(_floor) ?? false)
        .toList();
    final dot = _userUV();
    final margin = ((_userAccuracy ?? 10) / _buildingWidthMeters).clamp(0.15, 0.5,);
    final showDot =
        dot != null &&
        dot.u >= -margin &&
        dot.u <= 1 + margin &&
        dot.v >= -margin &&
        dot.v <= 1 + margin;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: AppColors.blue_background,
        surfaceTintColor: AppColors.blue_background,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blue_background,
          statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
          statusBarBrightness: _d ? Brightness.dark : Brightness.light,
        ),
        title: Text(
          '$_building Map',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: _viewer,
              minScale: 1.0,
              maxScale: 8.0,
              onInteractionUpdate: (_) {
                setState(() => _zoom = _viewer.value.getMaxScaleOnAxis());
              },
              child: Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Image.asset(
                      'assets/images/$_building${_floorFile(_floor)}.png',
                      errorBuilder: (_, __, ___) =>
                          const Text('Map not available'),
                    ),
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final size = Size(box.maxWidth, box.maxHeight);
                          return GestureDetector(
                            onTapUp: (details) {
                              for (final room in floorRooms) {
                                final uv = room.uv;
                                if (uv != null &&
                                    uv.isNotEmpty &&
                                    _roomPath(
                                      uv,
                                      size,
                                    ).contains(details.localPosition)) {
                                  _onRoomTap(room);
                                  break;
                                }
                              }
                            },
                            child: CustomPaint(
                              painter: _RoomsPainter(floorRooms, _roomPath),
                            ),
                          );
                        },
                      ),
                    ),
                    if (showDot)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: TweenAnimationBuilder<Offset>(
                            tween: Tween<Offset>(
                              begin: Offset(dot.u, dot.v),
                              end: Offset(dot.u, dot.v),
                            ),
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOut,
                            builder: (context, smoothPos, _) {
                              return CustomPaint(
                                painter: _UserDotPainter(
                                  u: smoothPos.dx,
                                  v: smoothPos.dy,
                                  accuracy: _userAccuracy ?? 0,
                                  buildingWidthMeters: _buildingWidthMeters,
                                  zoom: _zoom,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Floor buttons in the bottom-right corner
          if (_availableFloors.length > 1)
            Positioned(
              right: 16,
              bottom: 24,
              child: Column(
                children: _availableFloors.reversed.map((f) {
                  final active = f == _floor;
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FloatingActionButton.small(
                      heroTag: 'floor_$f',
                      backgroundColor: active ? Colors.blue : Colors.white,
                      foregroundColor: active ? Colors.white : Colors.black87,
                      onPressed: () => setState(() {
                        _floor = f;
                        _didInitialFloor = true;
                        _anchorAlt = _userAlt;
                      }),
                      child: Text(_floorLabel(f)),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoomsPainter extends CustomPainter {
  final List<Room> rooms;
  final Path Function(List<List<double>>, Size) buildPath;

  _RoomsPainter(this.rooms, this.buildPath);

  Color _colorFor(String status) {
    if (status == 'AVAILABLE') return Colors.green;
    if (status == 'CLAIMED') return Colors.orange;
    return Colors.red;
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final room in rooms) {
      final uv = room.uv;
      if (uv == null || uv.isEmpty) continue;
      final color = _colorFor(room.availability);
      final path = buildPath(uv, size);

      canvas.drawPath(path, Paint()..color = color.withOpacity(0.28));
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoomsPainter old) => old.rooms != rooms;
}

class _UserDotPainter extends CustomPainter {
  final double u, v, accuracy, buildingWidthMeters, zoom;

  _UserDotPainter({
    required this.u,
    required this.v,
    required this.accuracy,
    required this.buildingWidthMeters,
    required this.zoom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(u * size.width, v * size.height);

    // Translucent accuracy circle (scales with the map in real meters)
    if (accuracy > 0 && buildingWidthMeters > 0) {
      final radius = (accuracy / buildingWidthMeters) * size.width;
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = Colors.blue.withOpacity(0.18),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = Colors.blue.withOpacity(0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / zoom,
      );
    }

    // Solid blue dot (stays the same visual size when zooming)
    canvas.drawCircle(center, 9 / zoom, Paint()..color = Colors.white);
    canvas.drawCircle(center, 7 / zoom, Paint()..color = Colors.blue);
  }

  @override
  bool shouldRepaint(covariant _UserDotPainter old) =>
      old.u != u || old.v != v || old.accuracy != accuracy || old.zoom != zoom;
}
