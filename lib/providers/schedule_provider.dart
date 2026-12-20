import 'package:flutter/foundation.dart';

import '../models/schedule.dart';
import '../services/schedule_service.dart';

class ScheduleProvider extends ChangeNotifier {
  final Map<String, List<Schedule>> _schedules = {};
  final Set<String> _loading = {};
  final Map<String, String> _errors = {};

  String _key(String building, String room, DateTime date) {
    return '$building-$room-${date.year}-${date.month}-${date.day}';
  }

  List<Schedule> getSchedules(
    String building,
    String room,
    DateTime date,
  ) {
    return _schedules[_key(building, room, date)] ?? const [];
  }

  bool isLoading(
    String building,
    String room,
    DateTime date,
  ) {
    return _loading.contains(_key(building, room, date));
  }

  String? getError(
    String building,
    String room,
    DateTime date,
  ) {
    return _errors[_key(building, room, date)];
  }

  bool hasData(
    String building,
    String room,
    DateTime date,
  ) {
    return _schedules.containsKey(_key(building, room, date));
  }

  Future<void> loadSchedules({
    required String buildingCode,
    required String roomCode,
    required DateTime date,
    bool forceRefresh = false,
  }) async {
    final key = _key(buildingCode, roomCode, date);

    if (_loading.contains(key)) return;

    _loading.add(key);
    _errors.remove(key);
    notifyListeners();

    try {
      if (forceRefresh) {
        await ScheduleService.clearRoomCache(
          buildingCode: buildingCode,
          roomCode: roomCode,
          date: date,
        );
      }

      final result = await ScheduleService.fetchSchedules(
        buildingCode: buildingCode,
        roomCode: roomCode,
        date: date,
      );

      _schedules[key] = List.unmodifiable(result);
    } catch (e) {
      _errors[key] = e.toString();
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }
}
