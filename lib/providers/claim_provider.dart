import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/room.dart';

class ClaimProvider extends ChangeNotifier {
  static const String _api = 'https://suroom.youcantdrop.com/api';

  ClaimProvider() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen((_) => refresh());
  }

  StreamSubscription<User?>? _authSub;
  Room? _myClaim;
  bool _loading = false;

  Room? get myClaim => _myClaim;
  bool get hasClaim => _myClaim != null;
  bool get loading => _loading;


  Future<void> refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _myClaim = null;
      notifyListeners();
      return;
    }

    _loading = true;
    notifyListeners();
    try {
      final token = await user.getIdToken();
      if (token == null) {
        _myClaim = null;
        return;
      }

      final me = await http.get(
        Uri.parse('$_api/me'),
        headers: {'Authorization': token},
      );
      print('ME: status=${me.statusCode}');
      if (me.statusCode != 200) {
        _myClaim = null;
        return;
      }

      final data = jsonDecode(me.body);
      final c = data is Map ? data['claim'] : null;
      if (c is! Map) {
        _myClaim = null;
        return;
      }

      final building = c['building']?.toString();
      final code = c['room']?.toString();
      if (building == null || code == null) {
        _myClaim = null;
        return;
      }

      final r = await http.get(
        Uri.parse(
            '$_api/room/${Uri.encodeComponent(building)}/${Uri.encodeComponent(code)}'),
        headers: {'Authorization': token},
      );
      print('ROOM-API: status=${r.statusCode}');
      _myClaim = r.statusCode == 200
          ? Room.fromJson(jsonDecode(r.body) as Map<String, dynamic>)
          : null;
    } catch (e) {
      print('CLAIM-PROVIDER: error=$e');
      _myClaim = null;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }


  Future<String?> release() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return 'You are not signed in';
    try {
      final res = await http.delete(
        Uri.parse('$_api/claimroom'),
        headers: {'Authorization': token},
      );
      print('RELEASE: status=${res.statusCode}');
      if (res.statusCode == 200) {
        await refresh();
        return null;
      }
      try {
        final m = (jsonDecode(res.body)['e'] ?? '').toString();
        if (m.isNotEmpty) return m;
      } catch (_) {}
      return 'Error: ${res.statusCode}';
    } catch (e) {
      return 'Connection error: $e';
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

