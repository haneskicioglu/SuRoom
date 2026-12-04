import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/room.dart';

class RoomService {
static const String _baseUrl = 'https://suis.sabanciuniv.edu/prod/sis_api.room_service.api_get_rooms';
static const String _username = 'REDACTED';
static const String _password = 'REDACTED';

static const _cacheTime = Duration(hours: 24);
static const _prefsKey = 'rooms_cache';

static (DateTime, List<Room>)? _memory;

static Future<List<Room>> fetchRooms() async {
final now = DateTime.now();


final mem = _memory;
if (mem != null && now.difference(mem.$1) < _cacheTime) return mem.$2;


final prefs = await SharedPreferences.getInstance();
final saved = prefs.getString(_prefsKey);
if (saved != null) {
final data = jsonDecode(saved) as Map<String, dynamic>;
final time = DateTime.parse(data['time']);
if (now.difference(time) < _cacheTime) {
final list = (data['items'] as List)
.map((j) => Room.fromJson(j as Map<String, dynamic>))
.toList();
_memory = (time, list);
return list;
}
}


final url = Uri.parse(_baseUrl);
final auth = base64Encode(utf8.encode('$_username:$_password'));
final response =
await http.get(url, headers: {'Authorization': 'Basic $auth'});

if (response.statusCode != 200) {
throw Exception(
'Rooms could not be loaded: ${response.statusCode}\nBody: ${response.body}');
}

final decoded = jsonDecode(response.body);
List<dynamic> raw;
if (decoded is List) {
raw = decoded;
} else if (decoded is Map) {
raw = decoded.values.firstWhere((v) => v is List, orElse: () => []);
} else {
raw = [];
}

final rooms = raw
.map((item) => Room.fromJson(item as Map<String, dynamic>))
.toList();


_memory = (now, rooms);
await prefs.setString(
_prefsKey,
jsonEncode({
'time': now.toIso8601String(),
'items': rooms.map((r) => r.toJson()).toList(),
}),
);
return rooms;
}
}