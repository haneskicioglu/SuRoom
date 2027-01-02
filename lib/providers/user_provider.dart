import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:live_activities/live_activities.dart';
import 'package:http/http.dart' as http;

import '../models/room.dart';

import '../services/schedule_service.dart';
import '../services/room_cache.dart';

class UserProvider extends ChangeNotifier {
  static const String _api = 'https://suroom.youcantdrop.com/api';
  static const String _appGroupId = 'group.com.youcantdrop.suroom';
  final _liveActivities = LiveActivities();
  StreamSubscription? _laUpdateSub;
  UserProvider() {

    _initLiveActivities();
    var wasSignedIn = false;
    _authSub = FirebaseAuth.instance.authStateChanges().listen(
          (user) async {
        refresh();
        if (user != null) {
          wasSignedIn = true;
          _registerFCM();
        } else if (wasSignedIn) {

          wasSignedIn = false;
          await ScheduleService.clearAll();
          await RoomCache.clear();
          debugPrint('Local cache cleared');
        }
      },
    );
  }
  Future<void> _initLiveActivities() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    await _liveActivities.init(appGroupId: _appGroupId);

    _laUpdateSub = _liveActivities.activityUpdateStream.listen((event) {
      event.mapOrNull(
        active: (activity) {
          if (activity.activityToken.isNotEmpty) {
            syncLiveActivityToken(
              token: activity.activityToken,
              type: 'update',
              activityId: activity.activityId,
            );
          }
        },
        ended: (activity) => deleteLiveActivityToken(activity.activityId),
      );
    });
  }
  Future<void> syncLiveActivityToken({
    required String token,
    required String type,
    String? activityId,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final idToken = await user?.getIdToken();
    final appCheckToken = await FirebaseAppCheck.instance.getToken();
    if (user == null || idToken == null || appCheckToken == null) return;
    try {
      await http.post(
        Uri.parse('$_api/fcmlive'),
        headers: {
          'Content-Type': 'application/json',
          'x-firebase-appcheck': appCheckToken,
          'Authorization': idToken,
        },
        body: jsonEncode({
          'token': token,
          'type': type,
          if (activityId != null) 'activityId': activityId,
        }),
      );
    }
    catch (e) {
      print('USER-PROVIDER: live activity sync error=$e');
    }
  }
  Future<void> deleteLiveActivityToken(String activityId) async {
    final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (idToken == null) return;
    try {
      final appCheckToken = await FirebaseAppCheck.instance.getToken();
      if (appCheckToken == null) return;
      await http.delete(
        Uri.parse('$_api/fcmlive'),
        headers: {
          'Content-Type': 'application/json',
          'x-firebase-appcheck': appCheckToken,
          'Authorization': idToken,
        },
        body: jsonEncode({'activityId': activityId}),
      );
    } catch (e) {
      print('USER-PROVIDER: live activity delete error=$e');
    }
  }
  Future<void> _registerFCM() async {
    await FirebaseMessaging.instance.requestPermission();
    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken == null) return;
    await syncFcmToken(fcmToken);
  }
  Future<void> syncFcmToken(String newToken) async {
    final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (idToken == null) return;
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final lastToken = prefs.getString('last_fcm_token');
    final lastUid = prefs.getString('last_fcm_uid');
    if (lastToken == newToken && lastUid == userId) return;
    try {
      String? appCheckToken = await FirebaseAppCheck.instance.getToken();
      final res = await http.post(
        Uri.parse('$_api/fcm'),
        headers: {
          'Content-Type': 'application/json',
          'x-firebase-appcheck': appCheckToken!,
          'Authorization': idToken,
        },
        body: jsonEncode({
          'token': newToken,
          'platform': defaultTargetPlatform.name,
        }),
      );
      if (res.statusCode == 200) {
        await prefs.setString('last_fcm_token', newToken);
        await prefs.setString('last_fcm_uid', userId);
      }
    } catch (e) {
      print('USER-PROVIDER: error=$e');
    }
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
      _error = 'Could not connect. Check your internet connection.';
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

  Future<String?> updateName(String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return 'Name cannot be empty';
    if (_clubs.isNotEmpty) {
      return 'Board members of student clubs cannot change their name';
    }

    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return 'You are not signed in';

      final res = await http.patch(
        Uri.parse('$_api/me'),
        headers: {'Content-Type': 'application/json', 'Authorization': token},
        body: jsonEncode({'name': trimmed}),
      );
      if (res.statusCode != 200) return _errorOf(res);

      _name = trimmed;
      notifyListeners();
      return null;
    } catch (e) {
      return 'Connection error: $e';
    }
  }

  Future<void> _clearScheduleCache(String building, String code) =>
      ScheduleService.clearRoomCache(
        buildingCode: building,
        roomCode: code,
        date: DateTime.now(),
      );

  String _actionError(Object e) {
    if (e is TimeoutException) {
      return 'The server did not respond. Check your claim before trying again.';
    }
    if (e is http.ClientException || e is FirebaseAuthException) {
      return 'You need an internet connection to claim or release a room.';
    }
    return 'Something went wrong: $e';
  }

  Future<String?> claim(Room room, Map<String, dynamic> fields) async {
    try {
      final token = await FirebaseAuth.instance.currentUser
          ?.getIdToken()
          .timeout(const Duration(seconds: 10));
      if (token == null) return 'You are not signed in';
      final res = await http.post(
        Uri.parse('$_api/claimroom'),
        headers: {'Content-Type': 'application/json', 'Authorization': token},
        body: jsonEncode({
          'building': room.building,
          'room': room.code,
          ...fields,
        }),
      ).timeout(const Duration(seconds: 15));
      print('CLAIM: status=${res.statusCode} body=${res.body}');
      if (res.statusCode == 200) {
        await _clearScheduleCache(room.building, room.code);
        _revision++;
        await refresh();
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          final until = DateTime.tryParse(_claim?['until']?.toString() ?? '');
          final id = '${FirebaseAuth.instance.currentUser?.email?.split('@').first}-${room.building} ${room.code}';
          await _liveActivities.endAllActivities();
          await _liveActivities.createActivity(
            id,
            {
              'title': '${room.building} ${room.code} claimed',
              'body': 'Your location is being used.',
              'color': '#8B7B4E',
              'icon': 'antenna.radiowaves.left.and.right',
              if (until != null) 'endsAt': until.millisecondsSinceEpoch / 1000,
            },
            relevanceScore: 100,
          );
        }
        return null;
      }
      return _errorOf(res);
    } catch (e) {
      return _actionError(e);
    }
  }

  Future<String?> release() async {
    final released = _myClaim;
    try {
      final token = await FirebaseAuth.instance.currentUser
          ?.getIdToken()
          .timeout(const Duration(seconds: 10));
      if (token == null) return 'You are not signed in';
      final res = await http.delete(
        Uri.parse('$_api/claimroom'),
        headers: {
          'Authorization': token,
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
            'X-SuRoom-Live-Activity': 'true',
        },
      ).timeout(const Duration(seconds: 15));
      print('RELEASE: status=${res.statusCode}');
      if (res.statusCode == 200) {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          await _liveActivities.endAllActivities();
        }
        if (released != null) {
          await _clearScheduleCache(released.building, released.code);
        }
        _revision++;
        await refresh();
        return null;
      }
      return _errorOf(res);
    } catch (e) {
      return _actionError(e);
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _laUpdateSub?.cancel();
    super.dispose();
  }
}