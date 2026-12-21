import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:live_activities/live_activities.dart';
import 'package:http/http.dart' as http;

import '../models/room.dart';

import '../services/schedule_service.dart';

class UserProvider extends ChangeNotifier {
  static const String _api = 'https://suroom.youcantdrop.com/api';
  static const String _appGroupId = 'group.com.youcantdrop.suroom';
  static const _roomActivity = MethodChannel('suroom/room_activity');
  final _liveActivities = LiveActivities();
  final _pendingActivityTokens = <String, (String, String)>{};
  StreamSubscription<String>? _laStartSub;
  StreamSubscription? _laUpdateSub;
  String? _pendingLAStartToken;
  UserProvider() {
    // Refresh on login, clear on logout
    _initLiveActivities();
    _authSub = FirebaseAuth.instance.authStateChanges().listen(
      (user) {
        refresh();
        if (user != null) {
          _registerFCM();
          if (_pendingLAStartToken != null) {
            syncLiveActivityToken(
              token: _pendingLAStartToken!,
              type: 'start',
            );
          }
        }
      }
    );
  }
  Future<void> _initLiveActivities() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    await _liveActivities.init(appGroupId: _appGroupId);
    _laStartSub = _liveActivities.pushToStartTokenUpdateStream.listen((token) {
      if (token.isEmpty) return;
      _pendingLAStartToken = token;
      syncLiveActivityToken(token: token, type: 'start');
    });
    _laUpdateSub = _liveActivities.activityUpdateStream.listen((event) {
      event.mapOrNull(
        active: (activity) {
          final token = activity.activityToken;
          final uid = FirebaseAuth.instance.currentUser?.uid;
          if (uid != null && token.isNotEmpty) {
            _pendingActivityTokens[activity.activityId] = (uid, token);
            syncLiveActivityToken(
              token: token,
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
    if (user == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      if (type == 'start') {
        final lastToken = prefs.getString('last_la_start_token');
        final lastUid = prefs.getString('last_la_start_uid');
        if (lastToken == token && lastUid == user.uid) return;
      }

      final body = jsonEncode({
        'token': token,
        'type': type,
        if (activityId != null) 'activityId': activityId,
      });

      Future<http.Response?> register({bool refreshCredentials = false}) async {
        final idToken = await user.getIdToken(refreshCredentials);
        final appCheckToken = await FirebaseAppCheck.instance.getToken(
          refreshCredentials,
        );
        if (idToken == null || appCheckToken == null) return null;
        if (refreshCredentials &&
            (activityId == null ||
                (await _liveActivities.getPushToken(activityId)) != token)) {
          return null;
        }
        if (FirebaseAuth.instance.currentUser?.uid != user.uid) return null;
        if (type == 'update' &&
            _pendingActivityTokens[activityId] != (user.uid, token)) {
          return null;
        }
        return http.post(
          Uri.parse('$_api/fcmlive'),
          headers: {
            'Content-Type': 'application/json',
            'x-firebase-appcheck': appCheckToken,
            'Authorization': idToken,
          },
          body: body,
        );
      }

      var response = await register();
      final rejected =
          response?.statusCode == 401 || response?.statusCode == 403;
      if (type == 'update' && rejected) {
        response = await register(refreshCredentials: true) ?? response;
      }
      if (response?.statusCode != 200) {
        debugPrint(
          'USER-PROVIDER: fcmlive $type registration failed '
          '(status: ${response?.statusCode ?? 'unavailable'})',
        );
        return;
      }

      if (type == 'start') {
        await prefs.setString('last_la_start_token', token);
        await prefs.setString('last_la_start_uid', user.uid);
      } else if (_pendingActivityTokens[activityId] == (user.uid, token)) {
        _pendingActivityTokens.remove(activityId);
      }
    } catch (e) {
      print('USER-PROVIDER: live activity sync error=$e');
    }
  }
  Future<void> deleteLiveActivityToken(String activityId) async {
    _pendingActivityTokens.remove(activityId);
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

  Future<void> relayRoomLocation(Map<String, dynamic> claim) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final notificationId = claim['notificationId'];
    final locationStatus = claim['locationStatus'];
    final locationBody = claim['locationBody'];
    final updatedAt = claim['updatedAt'];
    if (notificationId is! String ||
        locationStatus is! String ||
        locationBody is! String ||
        updatedAt is! num) {
      return;
    }
    for (final entry in _pendingActivityTokens.entries) {
      final (owner, token) = entry.value;
      if (owner == uid) {
        unawaited(syncLiveActivityToken(
          token: token,
          type: 'update',
          activityId: entry.key,
        ));
      }
    }
    try {
      await _roomActivity.invokeMethod<void>('updateLocation', {
        'notificationId': notificationId,
        'locationStatus': locationStatus,
        'locationBody': locationBody,
        'updatedAt': updatedAt,
      });
    } catch (error) {
      debugPrint('Could not update the room Live Activity: $error');
    }
  }

  String? _roomNotificationId(String? email, Object? building, Object? room) {
    if (email == null || building == null || room == null) return null;
    return '${email.split('@').first}-$building $room';
  }

  Future<void> _dismissRoomActivity(String? notificationId) async {
    if (notificationId == null ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await _roomActivity.invokeMethod<void>('endClaim', notificationId);
    } catch (error) {
      debugPrint('Could not dismiss the room Live Activity: $error');
    }
  }

  Future<void> dismissCurrentRoomActivity() => _dismissRoomActivity(
    _roomNotificationId(
      FirebaseAuth.instance.currentUser?.email,
      _claim?['building'],
      _claim?['room'],
    ),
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
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null) return 'You are not signed in';
    final released = _myClaim;
    final building = _claim?['building'] ?? released?.building;
    final room = _claim?['room'] ?? released?.code;
    try {
      final res = await http.delete(
        Uri.parse('$_api/claimroom'),
        headers: {
          'Authorization': token,
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
            'X-SuRoom-Live-Activity': 'true',
        },
      );
      print('RELEASE: status=${res.statusCode}');
      if (res.statusCode == 200) {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          try {
            final response = jsonDecode(res.body);
            final notificationId = response is Map
                ? response['notificationId']
                : null;
            await _dismissRoomActivity(
              notificationId is String
                  ? notificationId
                  : _roomNotificationId(user?.email, building, room),
            );
          } catch (error) {
            await _dismissRoomActivity(
              _roomNotificationId(user?.email, building, room),
            );
          }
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
      return 'Connection error: $e';
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _laStartSub?.cancel();
    _laUpdateSub?.cancel();
    super.dispose();
  }
}