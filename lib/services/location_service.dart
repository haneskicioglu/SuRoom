import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService {
  Future<void> ensurePermission({required bool background}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Location services are turned off.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Location permission was not granted.');
    }

    if (!background) return;

    if (permission != LocationPermission.always) {
      if (Platform.isIOS) {
        // Prompts for "Always" if still on "While Using"
        permission = await Geolocator.requestPermission();
      } else {
        var always = await Permission.locationAlways.status;
        if (!always.isGranted) {
          always = await Permission.locationAlways.request();
        }
        if (!always.isGranted) {
          throw StateError(
            'Allow location access all the time in system settings to track an active claim in the background.',
          );
        }
      }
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
        accuracy: background ? LocationAccuracy.high : LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 5 : 0,
      ),
    );
  }

  Stream<Position> getPositionStream({required bool background}) {
    final LocationSettings settings;
    if (Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: background ? LocationAccuracy.high : LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 0 : 1,
        intervalDuration: background
            ? const Duration(seconds: 30)
            : const Duration(milliseconds: 500)
      );
    } else if (Platform.isIOS) {
      settings = AppleSettings(
        accuracy: background ? LocationAccuracy.high : LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 0 : 1,
        pauseLocationUpdatesAutomatically: !background,
        showBackgroundLocationIndicator: background,
        allowBackgroundLocationUpdates: background
      );
    } else {
      settings = LocationSettings(
        accuracy: background ? LocationAccuracy.high : LocationAccuracy.bestForNavigation,
        distanceFilter: background ? 0 : 1,
      );
    }
    return Geolocator.getPositionStream(locationSettings: settings);
  }
}
