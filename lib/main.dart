import 'package:flutter/material.dart';
import 'package:SURoom/screens/room_schedule.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Firebase
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

// Screens
import 'app_colors.dart';
import 'screens/notifications_screen.dart';
import 'screens/campus_activities_screen.dart';
import 'screens/room_details.dart';
import 'screens/search_room_page.dart';
import 'screens/my_account_page.dart';
import 'screens/building_page.dart';
import 'screens/map_page.dart';
import 'screens/login.dart';
import 'screens/nearest_room.dart';
import 'screens/tour_screen.dart';
import 'screens/sensor_debug.dart';

// Services
import 'theme_controller.dart';
import 'services/auth_gate.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Debug authentication persistence
  final prefs = await SharedPreferences.getInstance();

  final user = await FirebaseAuth.instance
      .authStateChanges().first;

  debugPrint('Remember me: ${prefs.getBool('rememberMe')}');
  debugPrint('Saved username: ${prefs.getString('username')}');
  debugPrint('Firebase user: ${user?.uid}');
  debugPrint('Email verified: ${user?.emailVerified}');

  // Load saved theme
  await ThemeController.load();

  // Start application
  runApp(const SuRoomApp());
}



class SuRoomApp extends StatelessWidget {
  const SuRoomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SuRoom',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        colorSchemeSeed: AppColors.green,
        scaffoldBackgroundColor: AppColors.blue_background,
        fontFamily: 'Nexa',
      ),

      initialRoute: '/',

      routes: {
        '/': (context) => const AuthGate(),
        '/login': (context) => const LoginScreen(),
        '/notifications': (context) => const NotificationsScreen(),
        '/activities': (context) => const CampusActivitiesScreen(),
        '/room_details': (context) => const RoomDetails(),
        '/search_room_page': (context) => const SearchPage(),
        '/my_account_page': (context) => const Accountpage(),
        '/map_page': (context) => const MapPage(),
        '/building_map': (context) => const BuildingMap(),
        '/nearest_room': (context) => const FindRoomPage(),
        '/room_schedule': (context) => const RoomScheduleScreen(),
        '/tour_screen': (context) => const WebPageScreen(),
        '/sensor_debug': (context) => const SensorDebugScreen(),
      },
    );
  }
}

