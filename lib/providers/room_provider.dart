import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/room.dart';
import '../services/room_cache.dart';
import '../services/room_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/schedule_service.dart';

class RoomProvider extends ChangeNotifier {
  static const _retryDelay = Duration(seconds: 15);

  List<Room> _rooms = [];
  bool _busy = false;
  bool _loading = false;
  bool _loaded = false;
  bool _offline = false;
  bool _reloadAfterCurrentLoad = false;
  String? _error;
  Timer? _retryTimer;

  List<Room> get rooms => _rooms;
  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;

  // True while the list comes from the device instead of the server
  bool get offline => _offline;
  DateTime? get lastUpdated => RoomCache.savedAt;
  String? _uid = FirebaseAuth.instance.currentUser?.uid;

  // Another user signed in or out: drop the old list and load a new one
  void resetForUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _rooms = [];
    _loaded = false;
    notifyListeners();
    refreshAfterClaimChange();
  }

  Future<void> refreshAfterClaimChange() async {
    RoomService.invalidateRooms();
    if (_busy) {
      _reloadAfterCurrentLoad = true;
      return;
    }
    await load();
  }

  // Find one room by building and code, or null if it is not in the list
  Room? find(String building, String code) {
    for (final r in _rooms) {
      if (r.building == building && r.code == code) return r;
    }
    return null;
  }

  // GET /api/search via RoomService. Call again to refresh after a claim or release.
  // silent: retry in the background without showing the loading state.
  Future<void> load({bool silent = false}) async {
    if (_busy) return;
    _busy = true;
    _retryTimer?.cancel();
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final result = await RoomService.fetchRooms();
      // Still offline after a retry: keep the list that is already shown
      if (!silent || !RoomService.offline || _rooms.isEmpty) {
        _rooms = result;
      }
      _loaded = true;
      if (!RoomService.offline) unawaited(ScheduleService.prefetchToday(_rooms));
      _error = null;
    } catch (e) {
      if (!silent) _error = '$e';
    } finally {
      _busy = false;
      _loading = false;
      _offline = RoomService.offline;
      notifyListeners();
      if (_offline) {
        _retryTimer = Timer(_retryDelay, () => load(silent: true));
      }
      if (_reloadAfterCurrentLoad) {
        _reloadAfterCurrentLoad = false;
        await load();
      }
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }
}