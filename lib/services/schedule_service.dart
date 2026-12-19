import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/schedule.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ScheduleService {
  static const String _host = 'https://suroom.youcantdrop.com/api';
  static const _cacheTime = Duration(minutes: 30);

  static final Map<String, (DateTime, List<Schedule>)> _memory = {};

  static String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

  static Future<void> clearRoomCache({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
  }) async {
    final key = '$buildingCode $roomCode ${_dateStr(date)}';
    _memory.remove(key);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('schedule_$key');
  }
  static Future<List<Schedule>> fetchSchedules({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
  }) async {
    final day = _dateStr(date);
    final key = '$buildingCode $roomCode $day';
    final now = DateTime.now();

    final mem = _memory[key];
    if (mem != null && now.difference(mem.$1) < _cacheTime) return mem.$2;

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('schedule_$key');
    if (saved != null) {
      try {
        final data = jsonDecode(saved) as Map<String, dynamic>;
        final time = DateTime.parse(data['time'] as String);
        if (now.difference(time) < _cacheTime) {
          final list = (data['items'] as List)
              .map((j) => Schedule.fromJson(j as Map<String, dynamic>))
              .toList();
          _memory[key] = (time, list);
          return list;
        }
      } catch (_) {
        await prefs.remove('schedule_$key');
      }
    }

    final url = Uri.parse('$_host/schedule/'
        '${Uri.encodeComponent(buildingCode)}/'
        '${Uri.encodeComponent(Uri.encodeComponent(roomCode))}/$day');
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final response = await http.get(
      url,
      headers: {if (token != null) 'Authorization': token},
    );

    if (response.statusCode != 200) {
      throw Exception('Schedules could not be loaded: ${response.statusCode}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    List<dynamic> raw;
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map) {
      raw = decoded.values.firstWhere((v) => v is List, orElse: () => []) as List;
    } else {
      raw = [];
    }

    final schedules = raw
        .map((item) => Schedule.fromJson(item as Map<String, dynamic>))
        .toList();

    _memory[key] = (now, schedules);
    await prefs.setString(
      'schedule_$key',
      jsonEncode({
        'time': now.toIso8601String(),
        'items': schedules.map((s) => s.toJson()).toList(),
      }),
    );
    return schedules;
  }
}