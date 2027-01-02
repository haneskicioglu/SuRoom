import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;

import '../models/room.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'room_cache.dart';

class RoomService {
  static const String _host = 'https://suroom.youcantdrop.com/api';
  static const _cacheTime = Duration(seconds: 1);
  static int _generation = 0;
  static (DateTime, List<Room>, String?)? _memory;

  /// Son oda isteğinde sunucuya ulaşılamadıysa true.
  static bool offline = false;

  static void invalidateRooms() {
    _generation++;
    _memory = null;
  }

  static Future<List<Room>> fetchRooms() async {
    final now = DateTime.now();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final generation = _generation;
    final mem = _memory;
    if (mem != null && mem.$3 == uid && now.difference(mem.$1) < _cacheTime) {
      debugPrint('Returning cached rooms...');
      return mem.$2;
    }

    final url = Uri.parse('$_host/search');
    final http.Response response;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      debugPrint('Fetching rooms from $url');
      response = await http.get(
        url,
        headers: {if (token != null) 'Authorization': token},
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode >= 500) {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      // Sunucuya ulaşılamadı: telefondaki kopyayı kullan
      offline = true;
      final saved = RoomCache.read();
      if (saved.isEmpty) rethrow;
      debugPrint('Offline: ${saved.length} rooms loaded from Hive');
      return saved.map(Room.fromJson).toList();
    }

    offline = false;

    if (response.statusCode != 200) {
      throw Exception(
          'Rooms could not be loaded: ${response.statusCode}\nBody: ${response.body}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    List<dynamic> raw;
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map) {
      raw =
      decoded.values.firstWhere((v) => v is List, orElse: () => []) as List;
    } else {
      raw = [];
    }

    final rooms = raw
        .map((item) => Room.fromJson(item as Map<String, dynamic>))
        .toList();

    // Anlık ve kişiye özel alanlar telefona yazılmaz
    try {
      await RoomCache.save(raw.map((item) {
        return {...item as Map<String, dynamic>}
          ..remove('availability')
          ..remove('currentEvent')
          ..remove('until')
          ..remove('schedule');
      }).toList());
      debugPrint('${rooms.length} rooms saved to Hive');
    } catch (e) {
      debugPrint('ROOM CACHE ERROR $e');
    }

    if (generation == _generation &&
        uid == FirebaseAuth.instance.currentUser?.uid) {
      _memory = (now, rooms, uid);
    }
    return rooms;
  }

  static Future<Room> fetchRoomDetail(String building, String code) async {
    final url = Uri.parse(
        '$_host/room/${Uri.encodeComponent(building)}/${Uri.encodeComponent(Uri.encodeComponent(code))}');
    final http.Response response;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      response = await http.get(
        url,
        headers: {'Authorization': ?token},
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode >= 500) {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      // Sunucuya ulaşılamadı: odayı telefondaki listeden bul
      for (final item in RoomCache.read()) {
        if (item['building'] == building && item['code'] == code) {
          debugPrint('Offline: $building $code loaded from Hive');
          return Room.fromJson(item);
        }
      }
      rethrow;
    }

    if (response.statusCode != 200) {
      throw Exception(
          'Room could not be loaded: ${response.statusCode}\nBody: ${response.body}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    return Room.fromJson(decoded as Map<String, dynamic>);
  }
}