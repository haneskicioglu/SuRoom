import 'package:flutter/foundation.dart';

import '../models/room.dart';
import '../services/room_service.dart';

class RoomProvider extends ChangeNotifier {
  List<Room> _rooms = [];
  bool _loading = false;
  bool _loaded = false;
  bool _reloadAfterCurrentLoad = false;
  String? _error;

  List<Room> get rooms => _rooms;
  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;

  Future<void> refreshAfterClaimChange() async {
    RoomService.invalidateRooms();
    if (_loading) {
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
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _rooms = await RoomService.fetchRooms();
      _loaded = true;
    } catch (e) {
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
      if (_reloadAfterCurrentLoad) {
        _reloadAfterCurrentLoad = false;
        await load();
      }
    }
  }
}