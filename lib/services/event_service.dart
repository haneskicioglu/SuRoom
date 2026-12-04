import '../models/campus_event.dart';
import '../models/schedule.dart';
import 'room_service.dart';
import 'schedule_service.dart';


class EventService {

  static const _excludedBuildings = {'KCC', 'OUT', 'SUNUM', 'ALT', 'COA', 'SC'};
  static const _cacheTime = Duration(minutes: 30);

  static List<CampusEvent>? _cache;
  static DateTime? _cacheAt;
  static Future<List<CampusEvent>>? _running;


  static int _ok = 0, _failed = 0, _total = 0, _eventType = 0;
  static int _droppedExam = 0, _droppedPast = 0, _droppedWord = 0;
  static String? _firstError;


  static String _norm(String s) =>
      s.toLowerCase().replaceAll('ı', 'i').replaceAll('i̇', 'i');

  /// Kinds of events shown as campus activities
  static const _activityWords = [
    'workshop', 'atölye', 'atolye',
    'club', 'kulüp', 'kulup',
    'tanişma', 'tanisma', 'meet', 'buluşma', 'bulusma',
    'seminar', 'seminer', 'talk', 'söyleşi', 'soylesi', 'panel',
    'conference', 'konferans', 'summit', 'zirve',
    'tournament', 'turnuva', 'game', 'oyun',
    'festival', 'concert', 'konser', 'party', 'parti',
    'orientation', 'oryantasyon', 'social', 'sosyal',
    'movie', 'film', 'screening', 'gösterim', 'gosterim',
    'podcast', 'etkinlik', 'event',
  ];

  static bool _isActivity(String name) {
    final n = _norm(name);
    return _activityWords.any(n.contains);
  }
  /// TA/LA sessions are not campus activities
  static bool _isTaLa(String name) {
    if (name.toLowerCase().contains('ta/la')) return true;
    return RegExp(r'\b(TA|LA)\b').hasMatch(name);
  }
  static bool _isExam(String name) {
    final n = _norm(name);
    return n.contains('exam') ||
        n.contains('midterm') ||
        n.contains('final') ||
        n.contains('quiz') ||
        n.contains('make-up') ||
        n.contains('makeup') ||
        n.contains('sinav') ||
        n.contains('telafi') ||
        n.contains('vize');
  }

  static Future<List<CampusEvent>> fetchUpcomingEvents() {
    final cached = _cache;
    if (cached != null && DateTime.now().difference(_cacheAt!) < _cacheTime) {
      return Future.value(cached);
    }
    return _running ??= _load().whenComplete(() => _running = null);
  }

  static Future<List<CampusEvent>> _load() async {
    _ok = 0;
    _failed = 0;
    _total = 0;
    _eventType = 0;
    _droppedExam = 0;
    _droppedPast = 0;
    _droppedWord = 0;
    _firstError = null;

    final rooms = (await RoomService.fetchRooms())
        .where((r) => !_excludedBuildings.contains(r.building_code))
        .toList();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final events = <CampusEvent>[];


    const batchSize = 4;
    for (var i = 0; i < rooms.length; i += batchSize) {
      final batch = rooms.skip(i).take(batchSize).toList();
      final results = await Future.wait(batch.map((r) async {
        try {
          final list = await ScheduleService.fetchSchedules(
            buildingCode: r.building_code,
            roomCode: r.room_code,
          );
          _ok++;
          _total += list.length;
          _eventType += list.where((s) => s.type == 'event').length;
          return list;
        } catch (e) {
          _failed++;
          _firstError ??= e.toString();
          return <Schedule>[];
        }
      }));

      for (var j = 0; j < batch.length; j++) {
        final room = batch[j];
        for (final s in results[j]) {
          if (s.type != 'event' || s.event_name.isEmpty) continue;
          if (_isExam(s.event_name) || _isTaLa(s.event_name)) {
            _droppedExam++;
            continue;
          }

          final start = DateTime.tryParse(s.start_date);
          final end = DateTime.tryParse(s.end_date) ?? start;
          if (start == null || end == null) continue;
          final endDay = DateTime(end.year, end.month, end.day);
          if (endDay.isBefore(today)) {
            _droppedPast++;
            continue;
          }

          if (!_isActivity(s.event_name)) {
            _droppedWord++;
            print('EXCLUDED EVENT: ${s.event_name}');
            continue;
          }
          final startDay = DateTime(start.year, start.month, start.day);
          events.add(CampusEvent(
            name: s.event_name,
            date: startDay.isBefore(today) ? today : startDay,
            beginTime: s.begin_time,
            endTime: s.end_time,
            buildingCode: room.building_code,
            roomCode: room.room_code,
            contactName: s.contact_name,
          ));
        }
      }
    }

    // Debug summary (remove when the list is tuned)
    print('EVENTS SUMMARY: rooms=${rooms.length} ok=$_ok failed=$_failed '
        'schedules=$_total eventType=$_eventType '
        'droppedExamOrTaLa=$_droppedExam droppedPast=$_droppedPast '
        'droppedWord=$_droppedWord kept=${events.length} firstError=$_firstError');

    events.sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.beginTime.compareTo(b.beginTime);
    });


    if (_failed == 0 || events.isNotEmpty) {
      _cache = events;
      _cacheAt = DateTime.now();
    }
    return events;
  }
}