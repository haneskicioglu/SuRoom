import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../theme_controller.dart';
import '../providers/location_provider.dart';
import '../providers/user_provider.dart';
import '../services/user_controller.dart';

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
  bool _testing = false;
  String _testingText = '';

  @override
  void initState() {
    super.initState();
    _load();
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
      _testing = false;
      _testingText = '';
    });
    try {
      final userProvider = context.read<UserProvider>();
      await userProvider.refresh();
      if (userProvider.error != null) {
        throw Exception(userProvider.error);
      }
      final saved = userProvider.settings;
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
      final error = await context.read<UserProvider>().updateSetting(
        key,
        value,
      );
      if (error != null) throw Exception(error);
    } catch (e) {
      if (!mounted) return;
      setState(() => _settings[key] = old);
      _message('Could not save: $e');
    }
  }
  
  Future<void> _debugTest() async {
    try {
      setState(() {
        _testing = true;
        _testingText = 'Gathering location...';
      });
      final position = await context.read<LocationProvider>().getCurrentPosition();
      setState(() {
        _testingText = 'Querying server...';
      });
      final whereami = await UserController.whereAmI(position);
      setState(() {
        _testing = false;
        _testingText = '';
      });
      if (!mounted) return;
      final response = whereami.entries.map((e) => '${e.key}: ${e.value}').join('\n');
      _message(response);
    } catch (e) {
      setState(() {
        _testing = false;
        _testingText = '';
      });
      if (!mounted) return;
      _message('Could not get location: $e');
    }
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
    title: Text(
      title,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.dark,
      ),
    ),
    subtitle: Text(
      subtitle,
      style: TextStyle(fontSize: 13, color: AppColors.grey),
    ),
  );

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: AppColors.teal),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12, color: AppColors.grey),
          ),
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
          icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Location',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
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
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.grey),
                    ),
                    TextButton(
                      onPressed: _load,
                      child: Text(
                        'Try again',
                        style: TextStyle(color: AppColors.teal),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _card([
                  _switch(
                    'useLocationOnMaps',
                    'Use location on maps',
                    'Show where you are on the campus map.',
                  ),
                  _switch(
                    'detectElevationChanges',
                    'Detect elevation changes',
                    'Detect when you move to another floor.',
                  ),
                  _note(
                    'Elevation is calculated from GPS, so a change in '
                    'elevation shows that you went up or down a floor. '
                    'GPS elevation is less accurate than latitude and '
                    'longitude, so the floor shown on screen may change '
                    'unexpectedly. Turn this off to prevent that.',
                  ),
                  _switch(
                    'useLocationWhileClaimed',
                    'Use location while I have a claim',
                    'Allow background location to confirm your active room claim.',
                  ),
                ]),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _testing ? null : _debugTest,
                  icon: Icon(Icons.bug_report_outlined, color: AppColors.teal),
                  label: Text(
                    _testing ? _testingText : 'Request location information (debug)',
                    style: TextStyle(color: AppColors.teal),
                  ),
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
