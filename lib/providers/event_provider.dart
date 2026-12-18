import 'package:flutter/foundation.dart';

import '../models/campus_event.dart';
import '../services/event_service.dart';

class EventProvider extends ChangeNotifier {
  List<CampusEvent> _events = [];
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  List<CampusEvent> get events => _events;
  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _events = await EventService.fetchUpcomingEvents();
      _loaded = true;
    } catch (e) {
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}