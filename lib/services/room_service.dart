import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/room.dart';
import '../models/schedule.dart';

class RoomService {
  static const String _baseUrl = 'https://suis.sabanciuniv.edu/prod/sis_api.room_service.api_get_rooms';


  static const String _username = String.fromEnvironment('API_USERNAME');
  static const String _password = String.fromEnvironment('API_PASSWORD');

  static Future<List<Room>> fetchRooms() async {
    final url = Uri.parse(_baseUrl);
    final auth = base64Encode(utf8.encode('$_username:$_password'));

    final response = await http.get(
      url,
      headers: {'Authorization': 'Basic $auth'},
    );

    if (response.statusCode == 200) {
      final List<dynamic> jsonList = jsonDecode(response.body);
      return jsonList.map((jsonItem) {
        final json = jsonItem as Map<String, dynamic>;
        final schedules = (json['schedule'] as List? ?? [])
            .map((s) => Schedule.fromJson(s as Map<String, dynamic>))
            .toList();
        return Room.fromJson(json, schedule: schedules);
      }).toList();
    } else {
      throw Exception('Rooms could not be loaded: ${response.statusCode}');
    }
  }
}