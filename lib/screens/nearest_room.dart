import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../theme_controller.dart';

import '../models/room.dart';
import '../models/room_availability.dart';

import '../providers/room_provider.dart';
import '../providers/schedule_provider.dart';

import 'room_details.dart';
import '../providers/location_provider.dart';
import 'package:geolocator/geolocator.dart';

class FindRoomPage extends StatefulWidget {
  final VoidCallback? onBack;

  const FindRoomPage({
    super.key,
    this.onBack,
  });

  @override
  State<FindRoomPage> createState() =>
      _FindRoomPageState();
}

class _FindRoomPageState extends State<FindRoomPage> {
  Position? _myPos;

  Future<void> _loadPosition() async {
    try {
      final p = await context.read<LocationProvider>().getCurrentPosition();
      if (mounted && p != null) setState(() => _myPos = p);
    } catch (e) {
      debugPrint('LOCATION ERROR $e');
    }
  }

  double? _distanceTo(Room r) {
    final c = r.buildingCorners;
    if (_myPos == null || c == null || c.isEmpty) return null;
    final lat = c.map((p) => p[0]).reduce((a, b) => a + b) / c.length;
    final lng = c.map((p) => p[1]).reduce((a, b) => a + b) / c.length;
    return Geolocator.distanceBetween(_myPos!.latitude, _myPos!.longitude, lat, lng);
  }

  String _distanceText(Room room) {
    final d = _distanceTo(room);
    if (d == null) return '';
    return d < 1000 ? ' · ${d.round()} m' : ' · ${(d / 1000).toStringAsFixed(1)} km';
  }

  /// Önce boş odalar, sonra yakından uzağa (konum yoksa ada göre).
  List<Room> _sortForDisplay(List<Room> rooms) {
    final list = [...rooms];
    list.sort((a, b) {
      final fa = availabilityOf(a)?.isFree == true ? 0 : 1;
      final fb = availabilityOf(b)?.isFree == true ? 0 : 1;
      if (fa != fb) return fa - fb;

      final da = _distanceTo(a);
      final db = _distanceTo(b);
      if (da != null && db != null && da != db) {
        return ascending ? da.compareTo(db) : db.compareTo(da);
      }

      final n = roomName(a).compareTo(roomName(b));
      return ascending ? n : -n;
    });
    return list;
  }

  static const _seatOptions = [1, 10, 20, 50];

  static const _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const _excludedBuildings = {
    'KCC',
    'OUT',
    'SUNUM',
    'ALT',
    'COA',
    'SC',
  };

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];


  bool get _d => ThemeController.isDark.value;

  Color get _card => AppColors.cream;

  Color get _filterBg =>
      _d ? const Color(0xFF39564A) : AppColors.cream;

  Color get _freeBar =>
      _d ? AppColors.teal : AppColors.green;

  Color get _buttonText =>
      _d ? AppColors.onLime : AppColors.dark;

  Color get _buttonBorder =>
      _d ? AppColors.onLime : AppColors.teal;

  Color get _resetBg =>
      _d ? const Color(0xFFA6B473) : AppColors.lime;


  static TimeOfDay _defaultStart() => TimeOfDay.now();

  static TimeOfDay _defaultEnd() {
    final now = TimeOfDay.now();
    final m = now.hour * 60 + now.minute + 60;

    return m >= 24 * 60
        ? const TimeOfDay(hour: 23, minute: 59)
        : TimeOfDay(hour: m ~/ 60, minute: m % 60);
  }

  DateTime date = DateTime.now();

  TimeOfDay start = _defaultStart();

  TimeOfDay end = _defaultEnd();

  String building = 'Any building';

  int minSeats = 1;

  Set<String> facilities = {};

  bool ascending = true;


  String appliedBuilding = 'Any building';

  int appliedSeats = 1;

  Set<String> appliedFacilities = {};

  DateTime appliedDate = DateTime.now();

  TimeOfDay appliedStart = _defaultStart();

  TimeOfDay appliedEnd = _defaultEnd();


  late final RoomProvider _roomProvider;

  late final ScheduleProvider _scheduleProvider;

  int _batchId = 0;

  List<Room>? _lastRoomList;

  @override
  void initState() {
    super.initState();

    _roomProvider = context.read<RoomProvider>();

    _scheduleProvider = context.read<ScheduleProvider>();

    _roomProvider.addListener(_onRoomsChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (!_roomProvider.loaded &&
          !_roomProvider.loading) {
        _roomProvider.load();
      } else {
        _onRoomsChanged();
      }

      _loadPosition();
    });
  }

  @override
  void dispose() {
    _batchId++;

    _roomProvider.removeListener(_onRoomsChanged);

    super.dispose();
  }


  void _onRoomsChanged() {
    if (!mounted ||
        _roomProvider.loading ||
        _roomProvider.error != null) {
      return;
    }

    final rooms = _roomProvider.rooms;

    if (identical(_lastRoomList, rooms)) {
      return;
    }

    _lastRoomList = rooms;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      loadSchedules(filteredRooms);
    });

    WidgetsBinding.instance.ensureVisualUpdate();
  }


  List<Room> get allRooms {
    return _roomProvider.rooms
        .where(
          (room) =>
      !_excludedBuildings.contains(room.building),
    )
        .toList();
  }


  String roomName(Room room) {
    return '${room.building} ${room.code}';
  }

  String _hm(String? time) {
    if (time == null) return '';

    return time.length >= 5
        ? time.substring(0, 5)
        : time;
  }

  int _min(TimeOfDay time) {
    return time.hour * 60 + time.minute;
  }


  Future<void> loadSchedules(
      List<Room> rooms, {
        bool forceRefresh = false,
      }) async {
    final day = appliedDate;

    final currentBatch = ++_batchId;

    const batchSize = 4;

    for (var i = 0; i < rooms.length; i += batchSize) {
      if (!mounted || currentBatch != _batchId) {
        return;
      }

      final batch = rooms
          .skip(i)
          .take(batchSize)
          .toList();

      await Future.wait(
        batch.map((room) {
          return _scheduleProvider.loadSchedules(
            buildingCode: room.building,
            roomCode: room.code,
            date: day,
            forceRefresh: forceRefresh,
          );
        }),
      );
    }
  }


  Future<void> retrySchedule(Room room) async {
    await _scheduleProvider.refreshSchedules(
      buildingCode: room.building,
      roomCode: room.code,
      date: appliedDate,
    );
  }


  RoomAvailability? availabilityOf(Room room) {
    final loading = _scheduleProvider.isLoading(
      room.building,
      room.code,
      appliedDate,
    );

    final error = _scheduleProvider.getError(
      room.building,
      room.code,
      appliedDate,
    );

    final hasData = _scheduleProvider.hasData(
      room.building,
      room.code,
      appliedDate,
    );

    if (loading || error != null || !hasData) {
      return null;
    }

    final schedules = _scheduleProvider.getSchedules(
      room.building,
      room.code,
      appliedDate,
    );

    return RoomAvailability.compute(
      schedules,
      appliedDate,
      _min(appliedStart),
      _min(appliedEnd),
    );
  }


  List<String> get buildingOptions {
    final list = allRooms
        .map((room) => room.building)
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return [
      'Any building',
      ...list,
    ];
  }


  List<String> get facilityOptions {
    final set = <String>{};

    for (final room in allRooms) {
      set.addAll(room.attributes);
    }

    return set.toList()..sort();
  }


  List<Room> get filteredRooms {
    final result = allRooms.where((room) {
      final buildingMatch =
          appliedBuilding == 'Any building' ||
              room.building == appliedBuilding;

      final seatsMatch =
          room.capacity >= appliedSeats;

      final facilityMatch = room.attributes
          .toSet()
          .containsAll(appliedFacilities);

      return buildingMatch &&
          seatsMatch &&
          facilityMatch;
    }).toList();

    result.sort((a, b) {
      final comparison =
      roomName(a).compareTo(roomName(b));

      return ascending ? comparison : -comparison;
    });

    return result;
  }


  void find() {
    if (_min(end) <= _min(start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'End time must be later than start time.',
          ),
        ),
      );

      return;
    }

    setState(() {
      appliedBuilding = building;

      appliedSeats = minSeats;

      appliedFacilities = {...facilities};

      appliedDate = date;

      appliedStart = start;

      appliedEnd = end;
    });

    loadSchedules(filteredRooms);
  }


  void reset() {
    setState(() {
      date = DateTime.now();

      start = _defaultStart();

      end = _defaultEnd();

      building = 'Any building';

      minSeats = 1;

      facilities = {};

      ascending = true;

      appliedBuilding = 'Any building';

      appliedSeats = 1;

      appliedFacilities = {};

      appliedDate = date;

      appliedStart = start;

      appliedEnd = end;
    });

    loadSchedules(filteredRooms);
  }


  Widget _pickerTheme(
      BuildContext context,
      Widget? child,
      ) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: _d
            ? ColorScheme.dark(
          primary: AppColors.teal,
          onPrimary: AppColors.onLime,
          surface: AppColors.cream,
          onSurface: AppColors.dark,
        )
            : ColorScheme.light(
          primary: AppColors.teal,
          onPrimary: AppColors.cream,
          surface: AppColors.cream,
          onSurface: AppColors.dark,
        ),
      ),
      child: child!,
    );
  }


  Future<void> pickDate() async {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final lastDate = today.add(
      const Duration(days: 365),
    );

    final initialDate = date.isBefore(today)
        ? today
        : date.isAfter(lastDate)
        ? lastDate
        : date;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: lastDate,
      builder: _pickerTheme,
    );

    if (picked != null && mounted) {
      setState(() {
        date = picked;
      });
    }
  }


  Future<void> pickTime() async {
    final selectedStart = await showTimePicker(
      context: context,
      initialTime: start,
      helpText: 'Start time',
      builder: _pickerTheme,
    );

    if (selectedStart == null || !mounted) return;

    final selectedEnd = await showTimePicker(
      context: context,
      initialTime: end,
      helpText: 'End time',
      builder: _pickerTheme,
    );

    if (selectedEnd == null || !mounted) return;

    if (_min(selectedEnd) <= _min(selectedStart)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'End time must be later than start time.',
          ),
        ),
      );

      return;
    }

    setState(() {
      start = selectedStart;
      end = selectedEnd;
    });
  }


  void openFacilities() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _card,

      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  Text(
                    'Facilities',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,

                    children: facilityOptions.map((facility) {
                      final selected =
                      facilities.contains(facility);

                      return FilterChip(
                        avatar: AttributeTags
                            .attributeIcons[facility],

                        label: Text(
                          facility,
                          style: TextStyle(
                            color: selected && _d
                                ? AppColors.onLime
                                : AppColors.dark,
                          ),
                        ),

                        backgroundColor: AppColors.cream,

                        selectedColor: AppColors.lime,

                        checkmarkColor: _d
                            ? AppColors.onLime
                            : AppColors.teal,

                        side: BorderSide(
                          color: AppColors.teal,
                        ),

                        selected: selected,

                        onSelected: (on) {
                          if (!mounted) return;

                          setState(() {
                            if (on) {
                              facilities.add(facility);
                            } else {
                              facilities.remove(facility);
                            }
                          });

                          setSheet(() {});
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }


  String fmt(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }


  String get dateText {
    return '${_weekdays[date.weekday - 1]}, '
        '${date.day} '
        '${_months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final roomProvider = context.watch<RoomProvider>();

    context.watch<ScheduleProvider>();

    final rooms = _sortForDisplay(filteredRooms);

    final loading = roomProvider.loading ||
        (!roomProvider.loaded &&
            roomProvider.error == null);

    final error = roomProvider.error;

    final freeCount = rooms.where((room) {
      return availabilityOf(room)?.isFree == true;
    }).length;

    final checkingCount = rooms.where((room) {
      final isLoading = _scheduleProvider.isLoading(
        room.building,
        room.code,
        appliedDate,
      );

      final hasData = _scheduleProvider.hasData(
        room.building,
        room.code,
        appliedDate,
      );

      final scheduleError = _scheduleProvider.getError(
        room.building,
        room.code,
        appliedDate,
      );

      return isLoading ||
          (!hasData && scheduleError == null);
    }).length;

    return Scaffold(
      backgroundColor: AppColors.blueBackground,

      appBar: AppBar(
        toolbarHeight: 80,

        backgroundColor: AppColors.blueBackground,

        surfaceTintColor: AppColors.blueBackground,

        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blueBackground,

          statusBarIconBrightness:
          _d ? Brightness.light : Brightness.dark,

          statusBarBrightness:
          _d ? Brightness.dark : Brightness.light,
        ),

        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new,
            color: AppColors.dark,
            size: 22,
          ),

          onPressed: () {
            if (widget.onBack != null) {
              widget.onBack!();
            } else {
              Navigator.maybePop(context);
            }
          },
        ),

        title: Text(
          'Find the Nearest Room',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,

          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.dark,
          ),
        ),
      ),

      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          20,
          0,
          20,
          24,
        ),

        itemCount: !loading &&
            error == null &&
            rooms.isNotEmpty
            ? rooms.length + 2
            : 2,

        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment:
              CrossAxisAlignment.stretch,

              children: [
                _filterCard(),

                const SizedBox(height: 12),

                _buttons(),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        loading
                            ? 'Loading rooms…'
                            : error != null
                            ? 'Rooms unavailable'
                            : '$freeCount of '
                            '${rooms.length} rooms free',

                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: AppColors.dark,
                        ),
                      ),
                    ),

                    TextButton(
                      onPressed: () {
                        setState(() {
                          ascending = !ascending;
                        });
                      },

                      child: Text(
                        _myPos != null
                            ? (ascending ? 'Nearest ↓' : 'Farthest ↑')
                            : (ascending ? 'A → Z ↓' : 'Z → A ↑'),

                        style: TextStyle(
                          color: AppColors.teal,
                        ),
                      ),
                    ),
                  ],
                ),

                if (!loading &&
                    error == null &&
                    checkingCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: 10,
                    ),

                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [
                        LinearProgressIndicator(
                          color: AppColors.teal,

                          backgroundColor:
                          AppColors.cream,

                          value: rooms.isEmpty
                              ? null
                              : (rooms.length -
                              checkingCount) /
                              rooms.length,
                        ),

                        const SizedBox(height: 6),

                        Text(
                          'Checking $checkingCount rooms…',

                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 8),

                if (loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 32,
                    ),

                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.teal,
                      ),
                    ),
                  )

                else if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 32,
                    ),

                    child: Column(
                      children: [
                        Text(
                          'Rooms could not be loaded.',

                          style: TextStyle(
                            color: AppColors.dark,
                          ),
                        ),

                        TextButton(
                          onPressed: () {
                            _lastRoomList = null;

                            _roomProvider.load();
                          },

                          child: Text(
                            'Try again',

                            style: TextStyle(
                              color: AppColors.teal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )

                else if (rooms.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 32,
                      ),

                      child: Center(
                        child: Text(
                          'No rooms match these filters.',

                          style: TextStyle(
                            color: AppColors.grey,
                          ),
                        ),
                      ),
                    ),
              ],
            );
          }

          if (!loading &&
              error == null &&
              index <= rooms.length) {
            return _roomCard(rooms[index - 1]);
          }

          return Padding(
            padding: const EdgeInsets.only(top: 12),

            child: Text(
              'Availability follows published room schedules.',

              style: TextStyle(
                fontSize: 13,
                color: AppColors.dark,
              ),
            ),
          );
        },
      ),
    );
  }


  Widget _filterCard() {
    return Material(
      color: _filterBg,

      borderRadius: BorderRadius.circular(8),

      clipBehavior: Clip.antiAlias,

      child: Column(
        children: [
          ListTile(
            leading: Icon(
              Icons.calendar_today_outlined,
              color: AppColors.teal,
            ),

            title: Text(
              dateText,

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),

            trailing: Icon(
              Icons.expand_more,
              color: AppColors.dark,
            ),

            onTap: pickDate,
          ),

          Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: AppColors.blueBackground,
          ),

          ListTile(
            leading: Icon(
              Icons.schedule,
              color: AppColors.teal,
            ),

            title: Text(
              '${fmt(start)} – ${fmt(end)}',

              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),

            onTap: pickTime,
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(
              8,
              0,
              8,
              8,
            ),

            child: Row(
              children: [
                Flexible(
                  child: PopupMenuButton<String>(
                    initialValue: building,

                    color: AppColors.cream,

                    onSelected: (value) {
                      setState(() {
                        building = value;
                      });
                    },

                    itemBuilder: (_) => buildingOptions
                        .map(
                          (item) => PopupMenuItem<String>(
                        value: item,

                        child: Text(
                          item,

                          style: TextStyle(
                            color: AppColors.dark,
                          ),
                        ),
                      ),
                    )
                        .toList(),

                    child: _chipText(building),
                  ),
                ),

                const SizedBox(width: 8),

                PopupMenuButton<int>(
                  initialValue: minSeats,

                  color: AppColors.cream,

                  onSelected: (value) {
                    setState(() {
                      minSeats = value;
                    });
                  },

                  itemBuilder: (_) => _seatOptions
                      .map(
                        (seats) => PopupMenuItem<int>(
                      value: seats,

                      child: Text(
                        '$seats+ seats',

                        style: TextStyle(
                          color: AppColors.dark,
                        ),
                      ),
                    ),
                  )
                      .toList(),

                  child: _chipText('$minSeats+ seats'),
                ),

                const Spacer(),

                IconButton(
                  onPressed: openFacilities,

                  icon: Badge(
                    isLabelVisible: facilities.isNotEmpty,

                    backgroundColor: AppColors.teal,

                    textColor: _d
                        ? AppColors.onLime
                        : AppColors.cream,

                    label: Text('${facilities.length}'),

                    child: Icon(
                      Icons.tune,
                      color: AppColors.teal,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _chipText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 12,
      ),

      child: Text(
        text,

        maxLines: 1,

        overflow: TextOverflow.ellipsis,

        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: _d ? Colors.white : AppColors.teal,
        ),
      ),
    );
  }


  Widget _buttons() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 60,

            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.lime,

                foregroundColor: _buttonText,

                elevation: 0,

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),

                  side: BorderSide(
                    color: _buttonBorder,
                  ),
                ),
              ),

              onPressed: find,

              child: const Text(
                'Find',

                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(width: 10),

        SizedBox(
          height: 60,
          width: 60,

          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: _resetBg,

              padding: EdgeInsets.zero,

              side: BorderSide(
                color: _buttonBorder,
              ),

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),

            onPressed: reset,

            child: Icon(
              Icons.refresh,
              color: _buttonText,
            ),
          ),
        ),
      ],
    );
  }


  Widget _roomCard(Room room) {
    final icons = room.attributes
        .where(
      AttributeTags.attributeIcons.containsKey,
    )
        .map(
          (attribute) =>
      AttributeTags.attributeIcons[attribute]!,
    )
        .toList();

    final availability = availabilityOf(room);

    final scheduleError = _scheduleProvider.getError(
      room.building,
      room.code,
      appliedDate,
    );

    final hasData = _scheduleProvider.hasData(
      room.building,
      room.code,
      appliedDate,
    );

    final checking = _scheduleProvider.isLoading(
      room.building,
      room.code,
      appliedDate,
    ) ||
        (!hasData && scheduleError == null);

    String status;

    String? detail;

    Color bar;

    if (checking) {
      status = 'Checking availability…';

      bar = AppColors.grey;
    }

    else if (scheduleError != null) {
      status = 'Schedule could not be loaded';

      bar = AppColors.grey;
    }

    else if (availability == null) {
      status = 'Availability unknown';

      bar = AppColors.grey;
    }

    else if (availability.isFree) {
      status = availability.until != null
          ? 'Free until ${_hm(availability.until)}'
          : 'Free for the rest of the day';

      bar = _freeBar;
    }

    else {
      final schedule = availability.current;

      if (schedule?.id == 'CLAIM') {
        status = availability.until != null
            ? 'Claimed until ${_hm(availability.until)}'
            : 'Claimed';

        detail = schedule?.occupier == 'you'
            ? 'Claimed by you'
            : 'Claimed by another student';

        bar = AppColors.darkYellow;
      } else {
        status = availability.until != null
            ? 'Reserved until ${_hm(availability.until)}'
            : 'Reserved';

        if (schedule != null) {
          detail = schedule.eventName.isNotEmpty
              ? schedule.eventName
              : '${schedule.courseInfo?['course'] ?? ''} '
              '${schedule.courseInfo?['title'] ?? ''}'
              .trim();
        }

        bar = AppColors.dark;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),

      child: Material(
        color: _card,

        borderRadius: BorderRadius.circular(8),

        clipBehavior: Clip.antiAlias,

        child: InkWell(
          onTap: () {
            Navigator.push(
              context,

              MaterialPageRoute(
                builder: (_) => const RoomDetails(),

                settings: RouteSettings(
                  arguments: {
                    'room': room,
                  },
                ),
              ),
            );
          },

          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: bar,
                  width: 4,
                ),
              ),
            ),

            padding: const EdgeInsets.fromLTRB(
              20,
              18,
              12,
              18,
            ),

            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,

                  children: [
                    Text(
                      roomName(room),

                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: AppColors.dark,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: 4,
                        ),

                        child: Wrap(
                          spacing: 4,
                          runSpacing: 6,
                          children: icons,
                        ),
                      ),
                    ),

                    Icon(
                      Icons.chevron_right,
                      size: 32,
                      color: AppColors.dark,
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                Text(
                  status,

                  style: TextStyle(
                    fontSize: 15,
                    color: AppColors.teal,
                  ),
                ),

                if (detail != null && detail.isNotEmpty)
                  Text(
                    detail,

                    maxLines: 1,

                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.dark,
                    ),
                  ),

                Text(
                  '${room.building} · ${room.capacity} seats${_distanceText(room)}',

                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.grey,
                  ),
                ),

                if (scheduleError != null)
                  TextButton.icon(
                    onPressed: () => retrySchedule(room),

                    icon: Icon(
                      Icons.refresh,
                      size: 18,
                      color: AppColors.teal,
                    ),

                    label: Text(
                      'Try Again',

                      style: TextStyle(
                        color: AppColors.teal,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}