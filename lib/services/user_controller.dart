import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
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

  static void clear() {
    current.value = null;
    _currentUid = null;
  }
}
