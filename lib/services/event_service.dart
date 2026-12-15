import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/campus_event.dart';

class EventService {
  static const String _url =
      'https://suroom.youcantdrop.com/api/searchevents?clubEvent=true';

  static const _excludedBuildings = {'KCC', 'OUT', 'SUNUM', 'ALT', 'COA', 'SC'};
  static const _cacheTime = Duration(minutes: 30);


  static const _dayCodes = {
    'M': DateTime.monday,
    'T': DateTime.tuesday,
    'W': DateTime.wednesday,
    'R': DateTime.thursday,
    'F': DateTime.friday,
    'S': DateTime.saturday,
    'U': DateTime.sunday,
  };

  static List<CampusEvent>? _cache;
  static DateTime? _cacheAt;
  static Future<List<CampusEvent>>? _running;

  // Türkiye sabit UTC+3
  static DateTime _istanbulToday() {
    final t = DateTime.now().toUtc().add(const Duration(hours: 3));
    return DateTime(t.year, t.month, t.day);
  }

  static DateTime? _istanbulDay(String s) {
    final p = DateTime.tryParse(s);
    if (p == null) return null;
    final t = p.toUtc().add(const Duration(hours: 3));
    return DateTime(t.year, t.month, t.day);
  }

  static bool _matchesDay(CampusEvent e, DateTime d) {
    if (e.repeatDays.isEmpty) return true;
    for (final c in e.repeatDays.toUpperCase().split('')) {
      if (_dayCodes[c] == d.weekday) return true;
    }
    return false;
  }

  static DateTime? nextDate(CampusEvent e) {
    final today = _istanbulToday();
    final start = _istanbulDay(e.startRepeat);
    final end = _istanbulDay(e.endRepeat) ?? start;
    if (start == null || end == null || end.isBefore(today)) return null;

    var d = start.isBefore(today) ? today : start;
    for (var i = 0; i < 7 && !d.isAfter(end); i++) {
      if (_matchesDay(e, d)) return d;
      d = d.add(const Duration(days: 1));
    }
    return null;
  }

  static Future<List<CampusEvent>> fetchUpcomingEvents() {
    final cached = _cache;
    if (cached != null && DateTime.now().difference(_cacheAt!) < _cacheTime) {
      return Future.value(cached);
    }
    return _running ??= _load().whenComplete(() => _running = null);
  }

  static Future<List<CampusEvent>> _load() async {
    final response = await http.get(Uri.parse(_url));
    if (response.statusCode != 200) {
      throw Exception('Events could not be loaded: ${response.statusCode}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final all = CampusEvent.listFromJson(decoded is List ? decoded : []);

    final upcoming = <(DateTime, CampusEvent)>[];
    for (final e in all) {
      if (e.eventName.isEmpty) continue;
      if (_excludedBuildings.contains(e.building)) continue;
      final d = nextDate(e);
      if (d == null) continue;
      upcoming.add((d, e));
    }

    upcoming.sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.startTime.compareTo(b.$2.startTime);
    });

    final events = upcoming.map((p) => p.$2).toList();
    _cache = events;
    _cacheAt = DateTime.now();
    return events;
  }
}