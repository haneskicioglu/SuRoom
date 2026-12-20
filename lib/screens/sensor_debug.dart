import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/location_provider.dart';

class SensorDebugScreen extends StatefulWidget {
  const SensorDebugScreen({super.key});

  @override
  State<SensorDebugScreen> createState() => _SensorDebugScreenState();
}

class _SensorDebugScreenState extends State<SensorDebugScreen> {
  late final LocationProvider _locationProvider;
  late final Object _locationRequest;

  @override
  void initState() {
    super.initState();
    _locationProvider = context.read<LocationProvider>();
    _locationRequest = _locationProvider.acquireForegroundTracking();
  }

  @override
  void dispose() {
    _locationProvider.releaseForegroundTracking(_locationRequest);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationProvider>();
    final position = location.position;
    final text = position == null
        ? 'Waiting for a location...'
        : 'Lat: ${position.latitude}, Lon: ${position.longitude}\n'
              'Alt: ${position.altitude}, Acc: ${position.accuracy} m';

    return Scaffold(
      appBar: AppBar(title: const Text('Sensor Debug')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tracking: ${location.isTracking ? (location.isBackground ? 'background' : 'foreground') : 'off'}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                location.error ?? text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
