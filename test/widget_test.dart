import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';
import '../lib/screens/login.dart';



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


