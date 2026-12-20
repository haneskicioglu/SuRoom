import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/schedule.dart';

class ScheduleService {
  static const String _host =
      'https://suroom.youcantdrop.com/api';

  static const Duration _cacheTime = Duration(minutes: 30);

  static final Map<String, (DateTime, List<Schedule>)>
      _memory = {};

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

    return jsonEncode([
      uid,
      buildingCode,
      roomCode,
      _dateStr(date),
    ]);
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

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('schedule_$key');
  }

  static void clearMemory() {
    _memory.clear();
  }

  static Future<List<Schedule>> fetchSchedules({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
    bool forceRefresh = false,
  }) async {
    final day = _dateStr(date);

    final key = _cacheKey(
      buildingCode,
      roomCode,
      date,
    );

    final now = DateTime.now();

    if (forceRefresh) {
      await clearRoomCache(
        buildingCode: buildingCode,
        roomCode: roomCode,
        date: date,
      );
    }

    final memory = _memory[key];

    if (memory != null &&
        now.difference(memory.$1) < _cacheTime) {
      return memory.$2;
    }

    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getString('schedule_$key');

    if (saved != null) {
      try {
        final data =
            jsonDecode(saved) as Map<String, dynamic>;

        final time = DateTime.parse(
          data['time'] as String,
        );

        if (now.difference(time) < _cacheTime) {
          final list = (data['items'] as List)
              .map(
                (item) => Schedule.fromJson(
                  item as Map<String, dynamic>,
                ),
              )
              .toList();

          _memory[key] = (time, list);

          return list;
        }
      } catch (_) {
        await prefs.remove('schedule_$key');
      }
    }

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

    final schedules = raw
        .map(
          (item) => Schedule.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList();

    _memory[key] = (now, schedules);

    await prefs.setString(
      'schedule_$key',
      jsonEncode({
        'time': now.toIso8601String(),
        'items': schedules
            .map((schedule) => schedule.toJson())
            .toList(),
      }),
    );

    return schedules;
  }
}
