import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule.dart';

import '../models/room.dart';
class ScheduleService {
  static const String _host =
      'https://suroom.youcantdrop.com/api';

  static const Duration _cacheTime = Duration(minutes: 30);

  static final Map<String, (DateTime, List<Schedule>)>
  _memory = {};


  static Future<Box<String>> _box() =>
      Hive.openBox<String>('schedules');

  static String _dateStr(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static String _cacheKey(
      String buildingCode,
      String roomCode,
      DateTime date,
      ) {
    final uid = FirebaseAuth.instance.currentUser?.uid;


    return Uri.encodeComponent(
      jsonEncode([
        uid,
        buildingCode,
        roomCode,
        _dateStr(date),
      ]),
    );
  }

  static Future<void> clearRoomCache({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
  }) async {
    final key = _cacheKey(
      buildingCode,
      roomCode,
      date,
    );

    _memory.remove(key);

    await (await _box()).delete(key);
  }
  static int _prefetchRun = 0;

  /// Bütün odaların bugünkü programını arka planda telefona kaydeder.
  static Future<void> prefetchToday(List<Room> rooms) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final run = ++_prefetchRun;
    final today = DateTime.now();
    var count = 0;

    Future<bool> loadOne(Room room) async {
      try {
        await fetchSchedules(
          buildingCode: room.building,
          roomCode: room.code,
          date: today,
        );
        return true;
      } catch (_) {
        return false;
      }
    }

    for (var i = 0; i < rooms.length; i += 4) {

      if (run != _prefetchRun ||
          uid != FirebaseAuth.instance.currentUser?.uid) {
        return;
      }

      final results =
      await Future.wait(rooms.skip(i).take(4).map(loadOne));
      count += results.where((ok) => ok).length;

      if (results.every((ok) => !ok)) break;
    }

    debugPrint('Schedules ready offline: $count of ${rooms.length}');
  }
  static void clearMemory() {
    _memory.clear();
  }


  static Future<void> clearAll() async {
    _memory.clear();

    await (await _box()).clear();


    final prefs = await SharedPreferences.getInstance();

    final oldKeys = prefs
        .getKeys()
        .where((key) => key.startsWith('schedule_'))
        .toList();

    for (final key in oldKeys) {
      await prefs.remove(key);
    }
  }

  static Future<List<Schedule>> fetchSchedules({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
    bool forceRefresh = false,
  }) async {
    final key = _cacheKey(
      buildingCode,
      roomCode,
      date,
    );

    final now = DateTime.now();

    final memory = _memory[key];

    if (!forceRefresh &&
        memory != null &&
        now.difference(memory.$1) < _cacheTime) {
      return memory.$2;
    }

    final box = await _box();

    final saved = _decodeSaved(box.get(key));

    if (!forceRefresh &&
        saved != null &&
        now.difference(saved.$1) < _cacheTime) {
      _memory[key] = saved;

      return saved.$2;
    }

    final List<Schedule> schedules;

    try {
      schedules = await _fetchRemote(
        buildingCode,
        roomCode,
        _dateStr(date),
      );
    } catch (e) {
      if (saved == null) rethrow;

      debugPrint('Schedule from Hive: $buildingCode $roomCode');

      return saved.$2;
    }

    _memory[key] = (now, schedules);

    try {
      await box.put(
        key,
        jsonEncode({
          'time': now.toIso8601String(),
          'items': schedules
              .map((schedule) => schedule.toJson())
              .toList(),
        }),
      );
    } catch (e) {
      debugPrint('SCHEDULE CACHE ERROR $e');
    }

    return schedules;
  }

  static (DateTime, List<Schedule>)? _decodeSaved(String? saved) {
    if (saved == null) return null;

    try {
      final data = jsonDecode(saved) as Map<String, dynamic>;

      final list = (data['items'] as List)
          .map(
            (item) => Schedule.fromJson(
          item as Map<String, dynamic>,
        ),
      )
          .toList();

      return (DateTime.parse(data['time'] as String), list);
    } catch (_) {
      return null;
    }
  }

  static Future<List<Schedule>> _fetchRemote(
      String buildingCode,
      String roomCode,
      String day,
      ) async {
    final url = Uri.parse(
      '$_host/schedule/'
          '${Uri.encodeComponent(buildingCode)}/'
          '${Uri.encodeComponent(Uri.encodeComponent(roomCode))}/'
          '$day',
    );

    final token = await FirebaseAuth
        .instance.currentUser
        ?.getIdToken();

    final response = await http.get(
      url,
      headers: {
        if (token != null) 'Authorization': token,
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'Schedules could not be loaded: '
            '${response.statusCode}',
      );
    }

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes),
    );

    List<dynamic> raw;

    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map) {
      raw = decoded.values.firstWhere(
            (value) => value is List,
        orElse: () => throw const FormatException(
          'Schedule list could not be found.',
        ),
      ) as List;
    } else {
      throw const FormatException(
        'Invalid schedule response.',
      );
    }

    return raw
        .map(
          (item) => Schedule.fromJson(
        item as Map<String, dynamic>,
      ),
    )
        .toList();
  }
}