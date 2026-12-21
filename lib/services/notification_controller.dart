import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationController {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static int? _foregroundId;

  static Future<void> init() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  static int _toIntId(String rawId) {
    return rawId.codeUnits.fold(0, (h, c) => (h * 31 + c) & 0x7fffffff);
  }
  static Color? _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    final clean = hex.replaceFirst('#', '');
    final value = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return value != null ? Color(value) : null;
  }
  static Future<void> show({
    required int id,
    required String title,
    required String body,
    bool isLive = false,
    String? chip,
    String? icon,
    String? largeIcon,
    Color? color,
    int? endsAtMs,
    bool silentUpdate = false,
  }) async {
    await init();

    final remainingMs = endsAtMs != null
        ? endsAtMs - DateTime.now().millisecondsSinceEpoch
        : null;
    final hasCountdown = remainingMs != null && remainingMs > 0;
    final displayTitle = hasCountdown ? '$title\u00A0\u00A0' : title;
    final androidDetails = AndroidNotificationDetails(
      'suroom_alerts',
      'SURoom Alerts',
      importance: Importance.high,
      priority: Priority.high,
      onlyAlertOnce: silentUpdate,
      ongoing: isLive,
      autoCancel: !isLive,
      requestPromotedOngoing: isLive,
      shortCriticalText: isLive && !hasCountdown ? chip : null,
      icon: (icon != null && icon.trim().isNotEmpty)
          ? icon.trim().replaceAll('.', '_')
          : null,
      largeIcon: largeIcon != null
          ? DrawableResourceAndroidBitmap(largeIcon)
          : null,
      color: color ?? const Color(0xFF00A86B),
      when: hasCountdown ? endsAtMs : null,
      showWhen: hasCountdown,
      usesChronometer: hasCountdown,
      chronometerCountDown: hasCountdown,
      timeoutAfter: hasCountdown ? remainingMs : null,
    );
    if (Platform.isAndroid && isLive && _foregroundId != id) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        try {
          await android.startForegroundService(
            id: id,
            title: displayTitle,
            body: body,
            notificationDetails: androidDetails,
            foregroundServiceTypes: {
              AndroidServiceForegroundType.foregroundServiceTypeLocation,
            },
          );
          _foregroundId = id;
          return;
        } catch (e) {
          // Falls back to a normal notification if Android blocks starting it
          debugPrint('Failed to start foreground service: $e');
        }
      }
    }
    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(),
    );

    await _plugin.show(
      id: id,
      title: displayTitle,
      body: body,
      notificationDetails: details,
    );
  }

  static Future<void> cancel(int id) async {
    await init();
    if (Platform.isAndroid) {
      try {
        await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.stopForegroundService();
      } catch (_) {}
      _foregroundId = null;
    }
    await _plugin.cancel(id: id);
  }

  static Future<void> handleData(Map<String, dynamic> data) async {
    final rawId = data['id']?.toString();
    if (rawId == null || rawId.isEmpty) return;

    final id = _toIntId(rawId);
    final action = data['action']?.toString() ?? 'create';

    if (action == 'delete') {
      await cancel(id);
      return;
    }

    final title = data['title']?.toString();
    final body = data['body']?.toString();
    if (title == null && body == null) return;
    await show(
      id: id,
      title: title ?? 'SuRoom',
      body: body ?? '',
      isLive: data['live'] == 'true',
      chip: data['chip']?.toString(),
      icon: data['icon']?.toString(),
      largeIcon: data['largeIcon']?.toString(),
      color: _parseColor(data['color']?.toString()),
      silentUpdate: action == 'update',
      endsAtMs: int.tryParse(data['endsAt']?.toString() ?? ''),
    );
  }
}