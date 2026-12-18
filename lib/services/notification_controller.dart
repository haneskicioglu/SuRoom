import 'package:flutter/foundation.dart';
import '../models/app_notification.dart';

class NotificationController {
  // Demo data only. Replace with the active user's inbox when available.
  static const _demo = [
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
      body: 'Don’t forget to check out so that other students know that '
          'the room is available',
    ),
    AppNotification(
      id: 'available',
      title: 'Room Available!',
      body: 'FENS G032 has no recorded activity going on right now',
    ),
  ];

  static final _items = ValueNotifier<List<AppNotification>>(_demo);
  static ValueListenable<List<AppNotification>> get items => _items;
  static int get unreadCount => _items.value.where((n) => !n.isRead).length;

  static void add(AppNotification item) {
    if (_items.value.any((n) => n.id == item.id)) return;
    _items.value = List.unmodifiable([item, ..._items.value]);
  }

  static void markRead(String id) {
    if (!_items.value.any((n) => n.id == id && !n.isRead)) return;
    _items.value = List.unmodifiable(
      _items.value.map((n) => n.id == id ? n.asRead() : n),
    );
  }

  static void remove(String id) {
    _items.value = List.unmodifiable(_items.value.where((n) => n.id != id));
  }

  static void resetDemo() => _items.value = _demo;
}
