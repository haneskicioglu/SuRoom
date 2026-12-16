import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class SensorDebugScreen extends StatefulWidget {
  const SensorDebugScreen({super.key});

  @override
  _SensorDebugScreenState createState() => _SensorDebugScreenState();
}

class _SensorDebugScreenState extends State<SensorDebugScreen> {
  String _location = 'Unknown';
  StreamSubscription<Position>? _positionStreamSubscription;

  @override
  void initState() {

    super.initState();
    _startLocationUpdates();
  }

  Future<bool> _requestBackgroundPermissions() async {
    // 1. Request foreground location
    final whenInUseStatus = await Permission.locationWhenInUse.request();
    if (!whenInUseStatus.isGranted) {
      if (whenInUseStatus.isPermanentlyDenied) await openAppSettings();
      return false;
    }

    // 2. Request background location
    final alwaysStatus = await Permission.locationAlways.request();
    if (!alwaysStatus.isGranted) {
      // Android 11+ often sends users straight to settings for "Allow all the time"
      await openAppSettings();
      return false;
    }

    // 3. On Android 13+, request notification permission for the foreground service banner
    if (Platform.isAndroid) {
      await Permission.notification.request();
    }

    return true;
  }
  Future<void> _startLocationUpdates() async {
    final hasPermission = await _requestBackgroundPermissions();
    if (!hasPermission) {
      if (mounted) {
        setState(() => _location = 'Background ("Always") location permission denied.');
      }
      return;
    }
    late LocationSettings locationSettings;
    if (Platform.isAndroid) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1,
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: "Location Tracking Active",
          notificationText: "Tracking location in background",
          enableWakeLock: true,
        ),
      );
    } else if (Platform.isIOS) {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 1,
      );
    }
    _positionStreamSubscription = Geolocator.getPositionStream(locationSettings: locationSettings).listen((Position position) {
      if (mounted) {
        setState(() {
          _location = 'Lat: ${position.latitude}, Lon: ${position.longitude}\nAlt: ${position.altitude}, Acc: ${position.accuracy}';
        });
      }
      debugPrint('BG Location: ${position.latitude}, ${position.longitude}');
    });
  }

  @override
  void dispose() {
    _positionStreamSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sensor Debug'),
      ),
      body: Center(
        child: Text(
          'Current Location:\n$_location',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20),
        ),
      ),
    );
  }
}