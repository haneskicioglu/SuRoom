import 'schedule.dart';


class RoomAvailability {
  final bool isFree;
  final String? until;
  final Schedule? current;
  const RoomAvailability({required this.isFree, this.until, this.current});

  static const _days = [
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'
  ];


  static int? _minutes(String t) {
    final parts = t.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  static DateTime? _day(String d) {
    final p = DateTime.tryParse(d);
    return p == null ? null : DateTime(p.year, p.month, p.day);
  }


  static bool _onDate(Schedule s, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final from = _day(s.start_date);
    final to = _day(s.end_date);
    if (from != null && day.isBefore(from)) return false;
    if (to != null && day.isAfter(to)) return false;
    if (s.day.isEmpty) return true; // no weekday given: date range decides
    return s.day.toLowerCase() == _days[date.weekday - 1];
  }


  static RoomAvailability compute(
      List<Schedule> schedules, DateTime date, int startMin, int endMin) {
    final today = schedules.where((s) => _onDate(s, date)).toList();


    for (final s in today) {
      final b = _minutes(s.begin_time);
      final e = _minutes(s.end_time);
      if (b == null || e == null) continue;
      if (b < endMin && e > startMin) {
        return RoomAvailability(isFree: false, until: s.end_time, current: s);
      }
    }


    String? next;
    int? nextMin;
    for (final s in today) {
      final b = _minutes(s.begin_time);
      if (b == null || b < startMin) continue;
      if (nextMin == null || b < nextMin) {
        nextMin = b;
        next = s.begin_time;
      }
    }
    return RoomAvailability(isFree: true, until: next);
  }
  static int? minutes(String t) => _minutes(t);
  static List<Schedule> onDate(List<Schedule> s, DateTime d) =>
      s.where((x) => _onDate(x, d)).toList();
}