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
    'useLocationOnMaps': true,
    'detectElevationChanges': true,
    'useLocationWhileClaimed': true,
  };

  bool get _d => ThemeController.isDark.value;

  final Map<String, bool> _settings = Map.of(_defaults);
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _errorOf(http.Response res) {
    try {
      final m = (jsonDecode(res.body)['e'] ?? '').toString();
      if (m.isNotEmpty) return m;
    } catch (_) {}
    return 'Error: ${res.statusCode}';
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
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
      print('LOCATION GET: status=${res.statusCode}');
      if (res.statusCode != 200) throw Exception(_errorOf(res));

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final saved = data['settings'];
      if (!mounted) return;
      setState(() {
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
      print('LOCATION PATCH: status=${res.statusCode} body=${res.body}');
      if (res.statusCode != 200) throw Exception(_errorOf(res));
    } catch (e) {
      if (!mounted) return;
      setState(() => _settings[key] = old);
      _message('Could not save: $e');
    }
  }

  void _debugTest() {
    String onOff(String k) => _settings[k]! ? 'ON' : 'OFF';
    _message('Maps: ${onOff('useLocationOnMaps')} · '
        'Elevation: ${onOff('detectElevationChanges')} · '
        'Claim: ${onOff('useLocationWhileClaimed')}');
  }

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

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: AppColors.teal),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: TextStyle(fontSize: 12, color: AppColors.grey)),
        ),
      ],
    ),
  );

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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _card([
            _switch('useLocationOnMaps', 'Use location on maps',
                'Show where you are on the campus map.'),
            _switch(
                'detectElevationChanges',
                'Detect elevation changes',
                'Detect when you move to another floor.'),
            _note(
                'Elevation is calculated from GPS, so a change in '
                    'elevation shows that you went up or down a floor. '
                    'GPS elevation is less accurate than latitude and '
                    'longitude, so the floor shown on screen may change '
                    'unexpectedly. Turn this off to prevent that.'),
            _switch(
                'useLocationWhileClaimed',
                'Use location while I have a claim',
                'Confirm that you are still in the room you claimed.'),
          ]),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _debugTest,
            icon: Icon(Icons.bug_report_outlined,
                color: AppColors.teal),
            label: Text('Test location settings (debug)',
                style: TextStyle(color: AppColors.teal)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: AppColors.teal),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}