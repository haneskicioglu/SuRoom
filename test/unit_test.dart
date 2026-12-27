import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/models/user.dart';
import '../lib/models/schedule.dart';
import 'package:SURoom/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Unit Tests', () {
    test('When there are empty fields in user', () {
      final user = AppUser.fromJson({
        'name': '',
        'email': 'test@sabanciuniv.edu',
        'emailVerified': false,
        'settings': '',
        'preferredClub': null ,
        'clubs': '',
        'claim': '',
      });

      expect(user.name, '');
      expect(user.email, 'test@sabanciuniv.edu');
      expect(user.emailVerified, false);
      expect(user.settings, isEmpty);
      expect(user.preferredClub, null);
      expect(user.clubs, isEmpty);
      expect(user.claim, isNull);
    });
    test('Correctly marks an exam event', () {
      final exam = Schedule.fromJson({'eventName': 'Midterm Exam'}).isExam;
      expect(exam , true);
    });
    test('Dark mode setting is saved and loaded again (persistence)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      await ThemeController.setDark(true);

      ThemeController.isDark.value = false;

      await ThemeController.load();

      expect(ThemeController.isDark.value, true);
    });
  });
}