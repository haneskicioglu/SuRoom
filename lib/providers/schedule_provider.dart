import 'package:flutter/foundation.dart';

import '../models/schedule.dart';
import '../services/schedule_service.dart';

class ScheduleProvider extends ChangeNotifier {
  final Map<String, List<Schedule>> _schedules = {};

  final Set<String> _loading = {};

  final Map<String, String> _errors = {};

  int _generation = 0;
  bool _disposed = false;

  String _key(
    String building,
    String room,
    DateTime date,
  ) {
    return '$building-$room-'
        '${date.year}-${date.month}-${date.day}';
  }

  List<Schedule> getSchedules(
    String building,
    String room,
    DateTime date,
  ) {
    final key = _key(building, room, date);

    return _schedules[key] ?? const [];
  }

  bool isLoading(
    String building,
    String room,
    DateTime date,
  ) {
    final key = _key(building, room, date);

    return _loading.contains(key);
  }

  String? getError(
    String building,
    String room,
    DateTime date,
  ) {
    final key = _key(building, room, date);

    return _errors[key];
  }

  bool hasData(
    String building,
    String room,
    DateTime date,
  ) {
    final key = _key(building, room, date);

    return _schedules.containsKey(key);
  }

  Future<void> loadSchedules({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
    bool forceRefresh = false,
  }) async {
    final key = _key(
      buildingCode,
      roomCode,
      date,
    );

    if (_disposed || _loading.contains(key)) return;

    final generation = _generation;

    _loading.add(key);
    _errors.remove(key);

    notifyListeners();

    try {
      final result = await ScheduleService.fetchSchedules(
        buildingCode: buildingCode,
        roomCode: roomCode,
        date: date,
        forceRefresh: forceRefresh,
      );

      if (_disposed || generation != _generation) return;

      _schedules[key] = List.unmodifiable(result);
    } catch (e) {
      if (_disposed || generation != _generation) return;

      _errors[key] = e.toString();

      debugPrint('SCHEDULE-PROVIDER: $e');
    } finally {
      if (!_disposed && generation == _generation) {
        _loading.remove(key);
        notifyListeners();
      }
    }
  }

  Future<void> refreshSchedules({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
  }) async {
    await loadSchedules(
      buildingCode: buildingCode,
      roomCode: roomCode,
      date: date,
      forceRefresh: true,
    );
  }

  void clear() {
    if (_disposed) return;

    _generation++;

    _schedules.clear();
    _loading.clear();
    _errors.clear();

    ScheduleService.clearMemory();

    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
