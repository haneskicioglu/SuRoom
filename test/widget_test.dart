// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:SURoom/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lib/screens/login.dart';
import '../lib/screens/search_room_page.dart';
import 'package:SURoom/theme_controller.dart';


void main() {
  testWidgets(
      'Shows "Username only" when user types a full email', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );


    await tester.enterText(find
        .byType(TextFormField)
        .first, 'duru@gmail.com');


    await tester.tap(find.text('Log in'));
    await tester.pump();

    expect(find.text('Username only'), findsOneWidget);
  });
  testWidgets('Shows required errors when login form is empty', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );


    await tester.tap(find.text('Log in'));
    await tester.pump();

    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
  });
}


