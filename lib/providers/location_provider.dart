import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../services/location_service.dart';
import '../services/user_controller.dart';
import 'user_provider.dart';

class LocationProvider extends ChangeNotifier with WidgetsBindingObserver {
  static const _whereAmIInterval = Duration(seconds: 25);

  final LocationService _service;
  final UserProvider _userProvider;
  StreamSubscription<Position>? _subscription;
  Timer? _claimExpiryTimer;
  Position? _position;
  String? _error;
  String? _rejectedClaimKey;
  String? _observedClaimKey;
  DateTime? _lastWhereAmI;
  int _generation = 0;
  int? _streamGeneration;
  final Set<Object> _foregroundRequests = {};
  bool _tracking = false;
  bool _background = false;
  bool _whereAmIInFlight = false;
  bool _disposed = false;

  LocationProvider({
    required LocationService service,
    required UserProvider userProvider,
  }) : _service = service,
       _userProvider = userProvider {
    WidgetsBinding.instance.addObserver(this);
    _userProvider.addListener(_onUserChanged);
    _onUserChanged();
  }

  Position? get position => _position;
  String? get error => _error;
  bool get isTracking => _tracking;
  bool get isBackground => _background;

  String? get _claimKey {
    final claim = _userProvider.claimInfo;
    final building = claim?['building']?.toString();
    final room = claim?['room']?.toString();
    if (building == null || room == null) return null;
    return '$building/$room/${claim?['until']}/${_userProvider.revision}';
  }

  bool get _shouldTrackInBackground {
    final key = _claimKey;
    return key != null &&
        key != _rejectedClaimKey &&
        _userProvider.setting('useLocationWhileClaimed');
  }

  bool get _shouldTrackInForeground =>
      _foregroundRequests.isNotEmpty &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      _userProvider.setting('useLocationOnMaps');

  void _onUserChanged() {
    final key = _claimKey;
    if (key != _observedClaimKey) {
      _observedClaimKey = key;
      _rejectedClaimKey = null;
      _claimExpiryTimer?.cancel();
      _claimExpiryTimer = null;
    }
    _scheduleReconcile();
  }

  Object acquireForegroundTracking() {
    final request = Object();
    _foregroundRequests.add(request);
    _scheduleReconcile();
    return request;
  }

  void releaseForegroundTracking(Object request) {
    if (_foregroundRequests.remove(request)) _scheduleReconcile();
  }

  Future<Position> getCurrentPosition() async {
    try {
      final position = await _service.getCurrentPosition(
        background: _shouldTrackInBackground,
      );
      _position = position;
      _error = null;
      notifyListeners();
      return position;
    } catch (error) {
      _error = error.toString();
      notifyListeners();
      rethrow;
    }
  }

  void _scheduleReconcile() {
    final generation = ++_generation;
    unawaited(_reconcile(generation));
  }

  Future<void> _reconcile(int generation) async {
    final background = _shouldTrackInBackground;
    final foreground = !background && _shouldTrackInForeground;

    if (!background && !foreground) {
      _streamGeneration = null;
      await _subscription?.cancel();
      if (generation != _generation) return;
      _subscription = null;
      _tracking = false;
      _background = false;
      _position = null;
      _error = null;
      notifyListeners();
      return;
    }

    if (_subscription != null && _tracking && _background == background) {
      return;
    }

    _streamGeneration = null;
    await _subscription?.cancel();
    _subscription = null;
    if (generation != _generation) return;

    try {
      await _service.ensurePermission(background: background);
      if (generation != _generation) return;

      _position ??= await _service.getLastKnownPosition();
      if (generation != _generation) return;
      _streamGeneration = generation;
      final subscription = _service
          .getPositionStream(background: background)
          .listen(
            (position) => _onPosition(position, generation),
            onError: (Object error) {
              if (generation != _streamGeneration) return;
              _error = error.toString();
              notifyListeners();
            },
          );
      if (generation != _generation) {
        await subscription.cancel();
        return;
      }

      _subscription = subscription;
      _tracking = true;
      _background = background;
      _error = null;
      notifyListeners();
    } catch (error) {
      if (generation != _generation) return;
      _tracking = false;
      _background = false;
      _error = error.toString();
      notifyListeners();
    }
  }

  void _onPosition(Position position, int generation) {
    debugPrint('LOC: pos=${position.latitude},${position.longitude} bg=$_background');
    if (_disposed || generation != _streamGeneration) return;
    _position = position;
    _error = null;
    notifyListeners();

    if (_background) _reportPosition(position);
  }

  void _reportPosition(Position position) {
    final claimKey = _claimKey;
    if (claimKey == null || _whereAmIInFlight) return;
    final now = DateTime.now();
    if (_lastWhereAmI != null &&
        now.difference(_lastWhereAmI!) < _whereAmIInterval) {
      return;
    }
    debugPrint('LOC: report claim=$claimKey inFlight=$_whereAmIInFlight');
    _lastWhereAmI = now;
    _whereAmIInFlight = true;
    unawaited(
      UserController.whereAmI(position).then((response) {
            if (_disposed || claimKey != _claimKey) return;
            final claim = response['claim'];
            if (claim is! Map) {
              _rejectedClaimKey = claimKey;
              _claimExpiryTimer?.cancel();
              _claimExpiryTimer = null;
              _scheduleReconcile();
              return;
            }

            final data = Map<String, dynamic>.from(claim);
            final expiresAt = DateTime.tryParse(
              data['expiresAt']?.toString() ?? '',
            );
            if (expiresAt == null) return;

            _claimExpiryTimer?.cancel();
            final remaining = expiresAt.difference(DateTime.now());
            if (remaining <= Duration.zero) {
              _rejectedClaimKey = claimKey;
              _scheduleReconcile();
              return;
            }
            _claimExpiryTimer = Timer(remaining, () {
              if (_claimKey != claimKey) return;
              _rejectedClaimKey = claimKey;
              _scheduleReconcile();
            });
          })
          .catchError((Object error) {
            if (_disposed) return;
            _error = 'Could not verify the active claim: $error';
            notifyListeners();
          })
          .whenComplete(() {
            _whereAmIInFlight = false;
          }),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _scheduleReconcile();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _streamGeneration = null;
    _userProvider.removeListener(_onUserChanged);
    WidgetsBinding.instance.removeObserver(this);
    _claimExpiryTimer?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
