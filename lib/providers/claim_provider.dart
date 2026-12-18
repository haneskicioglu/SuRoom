import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/room.dart';
import '../services/room_service.dart';

class ClaimProvider extends ChangeNotifier {
  static const _api = 'https://suroom.youcantdrop.com/api';
  late final StreamSubscription<User?> _authSub;
  String? _uid;
  Room? _myClaim;
  int _request = 0;
  int _revision = 0;
  int _session = 0;
  bool _loading = false;
  bool _writing = false;
  bool _closed = false;
  String? _error;

  ClaimProvider() {
    _authSub = FirebaseAuth.instance.userChanges().listen((user) {
      final uid = user?.emailVerified == true ? user?.uid : null;
      if (_uid == uid) return;
      _uid = uid;
      _session++;
      _request++;
      _myClaim = null;
      _loading = _writing = false;
      _error = null;
      _changed();
      if (uid != null) unawaited(refresh());
    });
  }

  Room? get myClaim => _myClaim;
  bool get hasClaim => _myClaim != null;
  bool get loading => _loading || _writing;
  int get revision => _revision;
  String? get error => _error;

  void _changed() {
    RoomService.invalidateRooms();
    _revision++;
    notifyListeners();
  }

  bool _active(int session) => !_closed && session == _session &&
      FirebaseAuth.instance.currentUser?.uid == _uid;

  Future<void> refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (_closed || _writing || user == null || user.uid != _uid) return;
    final session = _session;
    final id = ++_request;
    bool valid() => _active(session) && id == _request;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final token = await user.getIdToken();
      if (token == null) throw StateError('Missing token');
      final me = await http.get(Uri.parse('$_api/me'),
          headers: {'Authorization': token}).timeout(const Duration(seconds: 15));
      if (!valid()) return;
      if (me.statusCode != 200) throw StateError('Profile unavailable');
      final data = jsonDecode(utf8.decode(me.bodyBytes)) as Map;
      final claim = data['claim'];
      Room? next;
      if (claim != null) {
        final building = claim['building'] as String;
        final code = claim['room'].toString();
        next = await RoomService.fetchRoomDetail(building, code);
        if (!valid()) return;
        if (!next.isMyClaim) throw StateError('Inconsistent claim');
      }
      final changed = _myClaim?.building != next?.building ||
          _myClaim?.code != next?.code || _myClaim?.until != next?.until;
      _myClaim = next;
      if (changed) _changed();
    } catch (_) {
      if (valid()) _error = 'Could not verify your claim.';
    } finally {
      if (valid()) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<String?> claim(Room room, Map<String, dynamic> fields) =>
      _write(room, fields);

  Future<String?> release() => _write(null, const {});

  Future<String?> _write(Room? room, Map<String, dynamic> fields) async {
    if (_writing) return 'Another request is in progress.';
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != _uid) return 'Please sign in again.';
    final session = _session;
    _request++;
    _loading = false;
    _writing = true;
    notifyListeners();
    try {
      final token = await user.getIdToken();
      if (token == null || !_active(session)) return 'Session changed.';
      final uri = Uri.parse('$_api/claimroom');
      final headers = {'Authorization': token};
      final res = await (room == null
          ? http.delete(uri, headers: headers)
          : http.post(uri,
              headers: {...headers, 'Content-Type': 'application/json'},
              body: jsonEncode({...fields, 'building': room.building,
                'room': room.code}))).timeout(const Duration(seconds: 20));
      if (!_active(session)) return 'Session changed.';
      if (res.statusCode != 200) {
        try {
          final message = jsonDecode(utf8.decode(res.bodyBytes))['e'];
          if (message is String && message.isNotEmpty) return message;
        } catch (_) {}
        return 'Error: ${res.statusCode}';
      }
      _myClaim = room == null ? null : Room.fromJson({
        ...room.toJson(),
        'availability': 'CLAIMED',
        'currentEvent': {'id': 'CLAIM', 'occupier': 'you'},
        'until': fields['until'],
      });
      _error = null;
      _changed();
      return null;
    } catch (_) {
      if (_active(session)) _error = 'Could not verify your claim.';
      return 'Connection error. Check your claim before retrying.';
    } finally {
      if (_active(session)) {
        _writing = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _closed = true;
    unawaited(_authSub.cancel());
    super.dispose();
  }
}

    super.dispose();
  }
}

