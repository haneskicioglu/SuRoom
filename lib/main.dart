import 'package:flutter/material.dart';
import 'package:SURoom/screens/room_schedule.dart';

import 'app_colors.dart';
import 'screens/home_screen.dart';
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
import 'theme_controller.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.load();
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
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginScreen(),
        '/': (context) => const HomeScreen(),
        '/notifications': (context) => const NotificationsScreen(),
        '/activities': (context) => const CampusActivitiesScreen(),
        '/room_details': (context) => const RoomDetails(),
        '/search_room_page': (context) => const SearchPage(),
        '/my_account_page' : (context) => const Accountpage(),
        '/map_page' : (context) => const MapPage(),
        '/building_map' : (context) => const BuildingMap(),
        '/nearest_room' : (context) => const FindRoomPage(),
        '/room_schedule' : (context) => const RoomScheduleScreen(),
        '/tour_screen' : (context) => const WebPageScreen(),
        '/sensor_debug': (context) => const SensorDebugScreen(),
      }
    );
  }
}
