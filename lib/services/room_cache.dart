import 'dart:convert';

import 'package:hive_ce_flutter/hive_ce_flutter.dart';


class RoomCache {
  static const _boxName = 'rooms';
  static const _key = 'list';
  static const _timeKey = 'savedAt';


  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_boxName);
  }


  static Future<void> save(List<dynamic> rooms) =>
      Hive.box(_boxName).putAll({
        _key: rooms,
        _timeKey: DateTime.now().millisecondsSinceEpoch,
      });


  static List<Map<String, dynamic>> read() {
    final data = Hive.box(_boxName).get(_key);
    if (data == null) return [];

    return (jsonDecode(jsonEncode(data)) as List)
        .cast<Map<String, dynamic>>();
  }


  static DateTime? get savedAt {
    final ms = Hive.box(_boxName).get(_timeKey) as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }


  static Future<void> clear() => Hive.box(_boxName).clear();
}