import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/room.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RoomService {
  static const String _host = 'https://suroom.youcantdrop.com/api';
  static const _cacheTime = Duration(seconds: 1);
  static const _prefsKey = 'rooms_cache';

  static (DateTime, List<Room>)? _memory;


  static Future<List<Room>> fetchRooms() async {
    final now = DateTime.now();

    final mem = _memory;
    if (mem != null && now.difference(mem.$1) < _cacheTime) return mem.$2;

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKey);
    if (saved != null) {
      try {
        final data = jsonDecode(saved) as Map<String, dynamic>;
        final time = DateTime.parse(data['time'] as String);
        if (now.difference(time) < _cacheTime) {
          final list = (data['items'] as List)
              .map((j) => Room.fromJson(j as Map<String, dynamic>))
              .toList();
          _memory = (time, list);
          return list;
        }
      } catch (_) {
        await prefs.remove(_prefsKey);
      }
    }

    final url = Uri.parse('$_host/search');
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final response = await http.get(
      url,
      headers: {if (token != null) 'Authorization': token},
    );

    if (response.statusCode != 200) {
      throw Exception(
          'Rooms could not be loaded: ${response.statusCode}\nBody: ${response.body}');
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


  static Future<Room> fetchRoomDetail(String building, String code) async {
    final url = Uri.parse(
        '$_host/room/${Uri.encodeComponent(building)}/${Uri.encodeComponent(code)}');
    final response = await http.get(url);

    if (response.statusCode != 200) {
      throw Exception(
          'Room could not be loaded: ${response.statusCode}\nBody: ${response.body}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return Room.fromJson(decoded as Map<String, dynamic>);
  }
}