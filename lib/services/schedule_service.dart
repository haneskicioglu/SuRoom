import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/schedule.dart';

class ScheduleService {
  static const String _baseUrl = 'https://suis.sabanciuniv.edu/prod/sis_api.room_schedule_service.api_get_room_schedule?p_building_code=FMAN&p_room_code=G098';

  static const String _username =
  String.fromEnvironment('API_USERNAME');
  static const String _password =
  String.fromEnvironment('API_PASSWORD');


  static Future<List<Schedule>> fetchSchedules({
    required String buildingCode,
    required String roomCode,
  }) async {
    final url = Uri.parse(_baseUrl).replace(queryParameters: {
      'p_building_code': buildingCode,
      'p_room_code': roomCode,
    });
    final auth = base64Encode(utf8.encode('$_username:$_password'));

    final response = await http.get(
      url,
      headers: {'Authorization': 'Basic $auth'},
    );

    if (response.statusCode != 200) {
      throw Exception('Schedules could not be loaded: ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);


    List<dynamic> list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map) {
      list = decoded.values.firstWhere((v) => v is List, orElse: () => []);
    } else {
      list = [];
    }

    return list
        .map((item) => Schedule.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}