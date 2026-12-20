import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService {
  Future<void> ensurePermission({required bool background}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Location services are turned off.');
    }

    var whenInUse = await Permission.locationWhenInUse.status;
    if (!whenInUse.isGranted) {
      whenInUse = await Permission.locationWhenInUse.request();
    }
    if (!whenInUse.isGranted) {
      throw StateError('Location permission was not granted.');
    }

    if (!background) return;

    var always = await Permission.locationAlways.status;
    if (!always.isGranted) {
      always = await Permission.locationAlways.request();
    }
    if (!always.isGranted) {
      throw StateError(
        'Allow location access all the time in system settings to track an active claim in the background.',
      );
    }

    if (Platform.isAndroid) {
      await Permission.notification.request();
    }
  }

  Future<Position?> getLastKnownPosition() => Geolocator.getLastKnownPosition();

  Future<Position> getCurrentPosition({required bool background}) async {
    await ensurePermission(background: background);
    return Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: background ? 5 : 0,
      ),
    );
  }

  Stream<Position> getPositionStream({required bool background}) {
    final LocationSettings settings;
    if (Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 5 : 0,
        intervalDuration: background
            ? const Duration(seconds: 30)
            : const Duration(milliseconds: 500),
        foregroundNotificationConfig: background
            ? const ForegroundNotificationConfig(
                notificationTitle: 'SURoom active claim',
                notificationText:
                    'Your location is used in the background for your active claim.',
                enableWakeLock: true,
              )
            : null,
      );
    } else if (Platform.isIOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 5 : 0,
        pauseLocationUpdatesAutomatically: !background,
        showBackgroundLocationIndicator: background,
      );
    } else {
      settings = LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 5 : 0,
      );
    }
    return Geolocator.getPositionStream(locationSettings: settings);
  }
}
