import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';

class NotificationProvider extends ChangeNotifier {

  static const List<AppNotification> _demo = [
    AppNotification(
      id: 'lecture',
      title: 'Upcoming Lecture!',
      body: 'A lecture is about to start in 15 minutes in this room',
    ),

    AppNotification(
      id: 'event',
      title: 'Upcoming Event!',
      body: 'An event is going to take place in 15 minutes in this room',
    ),

    AppNotification(
      id: 'checkout',
      title: 'Leaving the room?',
      body: 'Don’t forget to check out so that other students know '
          'that the room is available',
    ),

    AppNotification(
      id: 'available',
      title: 'Room Available!',
      body: 'FENS G032 has no recorded activity going on right now',
    ),
  ];


  List<AppNotification> _notifications = _demo;

  String? _userId;


  List<AppNotification> get notifications =>
      _notifications;

  int get notificationCount =>
      _notifications.length;

  int get unreadCount =>
      _notifications.where((item) => !item.isRead).length;

  bool get hasUnread =>
      unreadCount > 0;

  bool get isEmpty =>
      _notifications.isEmpty;


  List<AppNotification> get unreadNotifications {
    return List.unmodifiable(
      _notifications.where((item) => !item.isRead),
    );
  }


  void addNotification(AppNotification notification) {
    final exists = _notifications.any(
      (item) => item.id == notification.id,
    );

    if (exists) return;

    _notifications = List.unmodifiable([
      notification,
      ..._notifications,
    ]);

    notifyListeners();
  }


  void markAsRead(String id) {
    final exists = _notifications.any(
      (item) => item.id == id && !item.isRead,
    );

    if (!exists) return;

    _notifications = List.unmodifiable(
      _notifications.map(
        (item) => item.id == id
            ? item.asRead()
            : item,
      ),
    );

    notifyListeners();
  }


  void markAllAsRead() {
    if (!hasUnread) return;

    _notifications = List.unmodifiable(
      _notifications.map(
        (item) => item.asRead(),
      ),
    );

    notifyListeners();
  }


  void removeNotification(String id) {
    final exists = _notifications.any(
      (item) => item.id == id,
    );

    if (!exists) return;

    _notifications = List.unmodifiable(
      _notifications.where(
        (item) => item.id != id,
      ),
    );

    notifyListeners();
  }


  void clearAll() {
    if (_notifications.isEmpty) return;

    _notifications = const [];

    notifyListeners();
  }


  void setUser(String? userId) {
    if (_userId == userId) {
      if (userId == null) clearAll();
      return;
    }

    _userId = userId;

    _notifications = userId == null
        ? const []
        : _demo;

    notifyListeners();
  }


  void resetDemo() {
    _notifications = _demo;

    notifyListeners();
  }
}
