import 'schedule.dart';

class RoomAvailability {
  final bool isFree;
  final String? until;
  final Schedule? current;
  const RoomAvailability({required this.isFree, this.until, this.current});


  static const _dayCodes = {
    'M': DateTime.monday,
    'T': DateTime.tuesday,
    'W': DateTime.wednesday,
    'R': DateTime.thursday,
    'F': DateTime.friday,
    'S': DateTime.saturday,
    'U': DateTime.sunday,
  };


  static const _istanbulOffset = Duration(hours: 3);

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
    if (p == null) return null;
    final ist = p.toUtc().add(_istanbulOffset);
    return DateTime(ist.year, ist.month, ist.day);
  }

  static bool _onDate(Schedule s, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final from = _day(s.startRepeat);
    final to = _day(s.endRepeat);
    if (from != null && day.isBefore(from)) return false;
    if (to != null && day.isAfter(to)) return false;
    if (s.repeatDays.isEmpty) return true;
    for (final c in s.repeatDays.toUpperCase().split('')) {
      if (_dayCodes[c] == date.weekday) return true;
    }
    return false;
  }

  static RoomAvailability compute(
      List<Schedule> schedules, DateTime date, int startMin, int endMin) {
    final today = schedules.where((s) => _onDate(s, date)).toList();

    for (final s in today) {
      final b = _minutes(s.startTime);
      final e = _minutes(s.endTime);
      if (b == null || e == null) continue;
      if (b < endMin && e > startMin) {
        return RoomAvailability(isFree: false, until: s.endTime, current: s);
      }
    }

    String? next;
    int? nextMin;
    for (final s in today) {
      final b = _minutes(s.startTime);
      if (b == null || b < startMin) continue;
      if (nextMin == null || b < nextMin) {
        nextMin = b;
        next = s.startTime;
      }
    }
    return RoomAvailability(isFree: true, until: next);
  }

  static int? minutes(String t) => _minutes(t);
  static List<Schedule> onDate(List<Schedule> s, DateTime d) =>
      s.where((x) => _onDate(x, d)).toList();
}