import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';


class ThemeController {
  static const _key = 'dark_mode';


  static final ValueNotifier<bool> isDark = ValueNotifier(false);


  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    isDark.value = prefs.getBool(_key) ?? false;
  }


  static Future<void> setDark(bool value) async {
    isDark.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}


