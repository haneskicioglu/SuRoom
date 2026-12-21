import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../models/user.dart';

class UserController {
  static const String _host = 'https://suroom.youcantdrop.com/api';

  static final ValueNotifier<AppUser?> current = ValueNotifier(null);
  static String? _currentUid;

  static Future<AppUser> loadIfNeeded() async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      clear();
      throw StateError('Cannot load a profile while signed out.');
    }

    final profile = current.value;
    if (_currentUid == firebaseUser.uid && profile != null) {
      return profile;
    }

    return refresh();
  }

  static Future<AppUser> refresh() async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      clear();
      throw StateError('Cannot load a profile while signed out.');
    }

    if (_currentUid != null && _currentUid != firebaseUser.uid) {
      clear();
    }

    final token = await firebaseUser.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Firebase did not provide an ID token.');
    }

    final response = await http.get(
      Uri.parse('$_host/me'),
      headers: {'Authorization': token},
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Profile could not be loaded: ${response.statusCode}\n'
        'Body: ${response.body}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const FormatException('Profile response must be a JSON object.');
    }

    if (FirebaseAuth.instance.currentUser?.uid != firebaseUser.uid) {
      throw StateError('The signed-in account changed while loading profile.');
    }

    final profile = AppUser.fromJson(Map<String, dynamic>.from(decoded));
    current.value = profile;
    _currentUid = firebaseUser.uid;
    return profile;
  }

  static Future<Map<String, dynamic>> whereAmI(Position location) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final authToken = await firebaseUser?.getIdToken();
    if (authToken == null || authToken.isEmpty) {
      throw StateError('Firebase did not provide an ID token.');
    }
    final appCheckToken = await FirebaseAppCheck.instance.getToken();
    if (appCheckToken == null || appCheckToken.isEmpty) {
      throw StateError('Firebase App Check did not provide a token.');
    }
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'X-Firebase-AppCheck': appCheckToken,
      if (authToken != null && authToken.isNotEmpty) 'Authorization': authToken,
    };
    final response = await http
        .post(
          Uri.parse('$_host/whereami'),
          headers: headers,
          body: jsonEncode({
            'latitude': location.latitude,
            'longitude': location.longitude,
            'accuracy': location.accuracy,
            'altitude': location.altitude,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception(
        'Location update failed: ${response.statusCode}\n${response.body}',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const FormatException('Location response must be a JSON object.');
    }
    debugPrint('LOC: whereami ok claim=${decoded['claim']}');
    return Map<String, dynamic>.from(decoded);
  }

  static void clear() {
    current.value = null;
    _currentUid = null;
  }
}
