import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/schedule.dart';

class ScheduleService {
  static const String _baseUrl = 'https://suis.sabanciuniv.edu/prod/sis_api.room_schedule_service.api_get_room_schedule?p_building_code=FMAN&p_room_code=G098';

  static const String _username = 'REDACTED';
  static const String _password = 'REDACTED';
  static const _cacheTime = Duration(minutes: 30);

  static final Map<String, (DateTime, List<Schedule>)> _memory = {};

  static Future<List<Schedule>> fetchSchedules({
    required String buildingCode,
    required String roomCode,
  }) async {
    final key = '$buildingCode $roomCode';
    final now = DateTime.now();


    final mem = _memory[key];
    if (mem != null && now.difference(mem.$1) < _cacheTime) return mem.$2;


    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('schedule_$key');
    if (saved != null) {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      final time = DateTime.parse(data['time']);
      if (now.difference(time) < _cacheTime) {
        final list = (data['items'] as List)
            .map((j) => Schedule.fromJson(j as Map<String, dynamic>))
            .toList();
        _memory[key] = (time, list);
        return list;
      }
    }


    final url = Uri.parse(_baseUrl).replace(queryParameters: {
      'p_building_code': buildingCode,
      'p_room_code': roomCode,
    });
    final auth = base64Encode(utf8.encode('$_username:$_password'));
    print('AUTH CHECK user=${_username.length} pass=${_password.length}');
    final response = await http.get(url, headers: {'Authorization': 'Basic $auth'});

    if (response.statusCode != 200) {
      throw Exception('Schedules could not be loaded: ${response.statusCode}');
    }


    final fixedBody = response.body.replaceAllMapped(
      RegExp(r'"contact_name":\s*(?!null\b|")([^,}\]]*)'),
          (m) => '"contact_name":"${m[1]!.trim()}"',
    );
    final decoded = jsonDecode(fixedBody);

    List<dynamic> raw;
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map) {
      raw = decoded.values.firstWhere((v) => v is List, orElse: () => []);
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