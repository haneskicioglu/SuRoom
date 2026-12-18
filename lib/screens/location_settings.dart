import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../app_colors.dart';
import '../theme_controller.dart';

const String _api = 'https://suroom.youcantdrop.com/api';

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  // Keys stored in the backend under user.settings
  static const Map<String, bool> _defaults = {
    'showNameOnClaims': true,
    'showClaimDescription': true,
    'claimExpiryReminder': true,
    'checkInReminder': true,
  };

  bool get _d => ThemeController.isDark.value;

  final Map<String, bool> _settings = Map.of(_defaults);
  String? _name;
  String? _email;
  Map? _claim;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _time(String? v) {
    if (v == null) return '';
    final t = DateTime.tryParse(v)?.toLocal();
    if (t == null) return v;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  String _errorOf(http.Response res) {
    try {
      final m = (jsonDecode(res.body)['e'] ?? '').toString();
      if (m.isNotEmpty) return m;
    } catch (_) {}
    return 'Error: ${res.statusCode}';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw Exception('You are not signed in');
      final res = await http.get(
        Uri.parse('$_api/me'),
        headers: {'Authorization': token},
      );
      print('Location GET: status=${res.statusCode}');
      if (res.statusCode != 200) throw Exception(_errorOf(res));

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final saved = data['settings'];
      if (!mounted) return;
      setState(() {
        _name = data['name']?.toString();
        _email = data['email']?.toString();
        _claim = data['claim'] is Map ? data['claim'] as Map : null;
        if (saved is Map) {
          for (final k in _defaults.keys) {
            if (saved[k] is bool) _settings[k] = saved[k] as bool;
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _update(String key, bool value) async {
    final old = _settings[key]!;
    setState(() => _settings[key] = value);
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw Exception('You are not signed in');
      final res = await http.patch(
        Uri.parse('$_api/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': token,
        },
        body: jsonEncode({
          'settings': {key: value},
        }),
      );
      print('Location PATCH: status=${res.statusCode} body=${res.body}');
      if (res.statusCode != 200) throw Exception(_errorOf(res));
    } catch (e) {
      if (!mounted) return;
      setState(() => _settings[key] = old);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    }
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Text(title,
        style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.dark)),
  );

  Widget _card(List<Widget> children) => Container(
    decoration: BoxDecoration(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(8),
    ),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _switch(String key, String title, String subtitle) => SwitchListTile(
    value: _settings[key]!,
    onChanged: (v) => _update(key, v),
    activeTrackColor: AppColors.teal,
    title: Text(title,
        style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.dark)),
    subtitle: Text(subtitle,
        style: TextStyle(fontSize: 13, color: AppColors.grey)),
  );

  Widget _info(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label,
              style: TextStyle(fontSize: 14, color: AppColors.grey)),
        ),
        Expanded(
          child: Text(value,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dark)),
        ),
      ],
    ),
  );

  String _claimText() {
    final c = _claim;
    if (c == null) return 'None';
    final room = '${c['building'] ?? ''} ${c['room'] ?? ''}'.trim();
    final until = c['until']?.toString();
    return until != null && until.isNotEmpty
        ? '$room (until ${_time(until)})'
        : room;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: AppColors.blue_background,
        surfaceTintColor: AppColors.blue_background,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blue_background,
          statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
          statusBarBrightness: _d ? Brightness.dark : Brightness.light,
        ),
        leading: IconButton(
          icon:
          Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Location',
            style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: AppColors.dark)),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppColors.teal))
          : _error != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.grey)),
              TextButton(
                onPressed: _load,
                child: Text('Try again',
                    style: TextStyle(color: AppColors.teal)),
              ),
            ],
          ),
        ),
      )
          : ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _section('Location'),
          _card([
            _switch('useMyLocation', 'Use Location',
                      'Your location is used to direct you to the nearest room.'),
                ],
              ),
          ]),
          _section('Claim visibility'),
          _card([
            _switch('showNameOnClaims', 'Show my name on claims',
                'Other students can see who claimed a room.'),
            _switch(
                'showClaimDescription',
                'Show claim description',
                'Your purpose and description are visible to students.'),
          ]),
        ],
    );
  }
}