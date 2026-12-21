import 'package:flutter/foundation.dart';
import '../services/notification_controller.dart';
import '../models/app_notification.dart';

class NotificationProvider extends ChangeNotifier {

  static const List<AppNotification> _demo = [];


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


  void addNotification(AppNotification notification,{bool showOnDevice = true}) {
    final exists = _notifications.any(
      (item) => item.id == notification.id,
    );

    if (exists) return;

    _notifications = List.unmodifiable([
      notification,
      ..._notifications,
    ]);

    notifyListeners();
    if (showOnDevice) {
    NotificationController.show(
      id: notification.id.hashCode,
      title: notification.title,
      body: notification.body,
    );
  }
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
