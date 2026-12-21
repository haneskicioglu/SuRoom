import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/room.dart';

import '../services/schedule_service.dart';

class UserProvider extends ChangeNotifier {
  static const String _api = 'https://suroom.youcantdrop.com/api';
  UserProvider() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(
          (_) => refresh(),
    );
  }

  StreamSubscription<User?>? _authSub;
  String? _name;
  String? _email;
  bool _emailVerified = false;
  Map<String, dynamic> _settings = {};
  Map<String, dynamic>? _claim;
  String? _preferredClub;
  List<Map<String, dynamic>> _clubs = [];
  Room? _myClaim;
  bool _loading = false;
  String? _error;
  int _revision = 0;
  int get revision => _revision;

  String? get name => _name;
  String? get email => _email;
  bool get emailVerified => _emailVerified;
  Map<String, dynamic> get settings => _settings;
  Map<String, dynamic>? get claimInfo => _claim;
  String? get preferredClub => _preferredClub;
  List<Map<String, dynamic>> get clubs => _clubs;
  Room? get myClaim => _myClaim;
  bool get hasClaim => _claim != null;
  bool get loading => _loading;
  String? get error => _error;

  bool setting(String key, {bool fallback = true}) {
    final v = _settings[key];
    return v is bool ? v : fallback;
  }

  void _clear() {
    _name = null;
    _email = null;
    _emailVerified = false;
    _settings = {};
    _claim = null;
    _preferredClub = null;
    _clubs = [];
    _myClaim = null;
  }

  String _errorOf(http.Response res) {
    try {
      final m = (jsonDecode(res.body)['e'] ?? '').toString();
      if (m.isNotEmpty) return m;
    } catch (_) {}
    return 'Error: ${res.statusCode}';
  }

  // GET /api/me, then GET /api/room/<building>/<room> if there is a claim
  Future<void> refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _clear();
      _error = null;
      notifyListeners();
      return;
    }

    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final token = await user.getIdToken();
      if (token == null) {
        _clear();
        return;
      }
      final me = await http.get(
        Uri.parse('$_api/me'),
        headers: {'Authorization': token},
      );
      print('ME: status=${me.statusCode}');
      if (me.statusCode != 200) {
        _error = _errorOf(me);
        return;
      }

      final data = jsonDecode(me.body) as Map<String, dynamic>;
      _name = data['name']?.toString();
      _email = data['email']?.toString();
      _emailVerified = data['emailVerified'] == true;
      _settings = data['settings'] is Map
          ? Map<String, dynamic>.from(data['settings'] as Map)
          : {};
      _claim = data['claim'] is Map
          ? Map<String, dynamic>.from(data['claim'] as Map)
          : null;
      _preferredClub = data['preferredClub']?.toString();
      _clubs = data['clubs'] is List
          ? (data['clubs'] as List)
          .whereType<Map>()
          .map((c) => Map<String, dynamic>.from(c))
          .toList()
          : [];
      _myClaim = await _loadClaimRoom(_claim, token);
    } catch (e) {
      print('USER-PROVIDER: error=$e');
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<Room?> _loadClaimRoom(dynamic c, String token) async {
    if (c is! Map) return null;
    final building = c['building']?.toString();
    final code = c['room']?.toString();
    if (building == null || code == null) return null;

    final r = await http.get(
      Uri.parse(
        '$_api/room/${Uri.encodeComponent(building)}/${Uri.encodeComponent(Uri.encodeComponent(code))}',
      ),
      headers: {'Authorization': token},
    );
    print('ROOM-API: status=${r.statusCode}');
    if (r.statusCode != 200) return null;
    return Room.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  }

  Future<String?> updateSetting(String key, bool value) async {
    final old = _settings[key];
    _settings[key] = value;
    notifyListeners();
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw Exception('You are not signed in');
      final res = await http.patch(
        Uri.parse('$_api/me'),
        headers: {'Content-Type': 'application/json', 'Authorization': token},
        body: jsonEncode({
          'settings': {key: value},
        }),
      );
      print('SETTINGS PATCH: status=${res.statusCode}');
      if (res.statusCode != 200) throw Exception(_errorOf(res));
      return null;
    } catch (e) {
      if (old == null) {
        _settings.remove(key);
      } else {
        _settings[key] = old;
      }
      notifyListeners();
      return '$e';
    }
  }
  // PATCH /api/me {preferredClub: <club url>}
  Future<String?> updatePreferredClub(String url) async {
    final old = _preferredClub;
    _preferredClub = url;
    notifyListeners();

    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw Exception('You are not signed in');
      final res = await http.patch(
        Uri.parse('$_api/me'),
        headers: {'Content-Type': 'application/json', 'Authorization': token},
        body: jsonEncode({'preferredClub': url}),
      );
      print('PREFERRED CLUB PATCH: status=${res.statusCode}');
      if (res.statusCode != 200) throw Exception(_errorOf(res));
      return null;
    } catch (e) {
      _preferredClub = old;
      notifyListeners();
      return '$e';
    }
  }

  Future<void> _clearScheduleCache(String building, String code) =>
      ScheduleService.clearRoomCache(
        buildingCode: building,
        roomCode: code,
        date: DateTime.now(),
      );
  Future<String?> claim(Room room, Map<String, dynamic> fields) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return 'You are not signed in';
    try {
      final res = await http.post(
        Uri.parse('$_api/claimroom'),
        headers: {'Content-Type': 'application/json', 'Authorization': token},
        body: jsonEncode({
          'building': room.building,
          'room': room.code,
          ...fields,
        }),
      );
      print('CLAIM: status=${res.statusCode} body=${res.body}');
      if (res.statusCode == 200) {
        await _clearScheduleCache(room.building, room.code);
        _revision++;
        await refresh();
        return null;
      }
      return _errorOf(res);
    } catch (e) {
      return 'Connection error: $e';
    }
  }

  Future<String?> release() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return 'You are not signed in';
    final released = _myClaim;
    try {
      final res = await http.delete(
        Uri.parse('$_api/claimroom'),
        headers: {'Authorization': token},
      );
      print('RELEASE: status=${res.statusCode}');
      if (res.statusCode == 200) {
        if (released != null) {
          await _clearScheduleCache(released.building, released.code);
        }
        _revision++;
        await refresh();
        return null;
      }
      return _errorOf(res);
    } catch (e) {
      return 'Connection error: $e';
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}