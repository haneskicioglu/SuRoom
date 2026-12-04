import 'package:flutter/material.dart';
import 'dart:async';
import 'package:geolocator/geolocator.dart';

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


  void _startLocationUpdates() {
    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 1,
    );
    _positionStreamSubscription = Geolocator.getPositionStream(locationSettings: locationSettings).listen((Position position) {
      setState(() {
        _location = 'Lat: ${position.latitude}, Lon: ${position.longitude}\nAlt: ${position.altitude}, Acc: ${position.accuracy}';
      });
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