import 'screens/club_preferences.dart';
import 'screens/location_settings.dart';
import 'screens/room_schedule.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'deeplink_handler.dart';

import 'dart:async';

// Firebase
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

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
import 'providers/location_provider.dart';

// Services
import 'theme_controller.dart';
import 'services/auth_gate.dart';
import 'services/user_controller.dart';
import 'services/location_service.dart';
import 'services/notification_controller.dart';

//providers
import 'package:provider/provider.dart';
import 'providers/schedule_provider.dart';
import 'providers/user_provider.dart';
import 'providers/room_provider.dart';
import 'providers/event_provider.dart';
import 'providers/notification_provider.dart';
import 'models/app_notification.dart';

import 'services/room_cache.dart';

import 'widgets/offline_banner.dart';

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await NotificationController.handleData(message.data);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RoomCache.init();


  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleAppAttestWithDeviceCheckFallbackProvider(),
  );

  // Debug authentication persistence
  final prefs = await SharedPreferences.getInstance();

  final user = await FirebaseAuth.instance.authStateChanges().first;



  try {
    await FirebaseAuth.instance.currentUser
        ?.reload()
        .timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('User reload skipped: $e');
  }


  final notificationProvider = NotificationProvider();
  await NotificationController.init();
  final userProvider = UserProvider();
  FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
  FirebaseMessaging.onMessage.listen((message) {
    final data = message.data;
    NotificationController.handleData(data);

    if (data['action'] == 'delete') return;

    notificationProvider.addNotification(
      AppNotification(
        id: data['id'] ??
            message.messageId ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        title: data['title'] ?? 'SuRoom',
        body: data['body'] ?? '',
      ),
      showOnDevice: false,
    );
  });

  FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
    if (FirebaseAuth.instance.currentUser == null) return;
    userProvider.syncFcmToken(newToken);
  });

  debugPrint('Remember me: ${prefs.getBool('rememberMe')}');
  debugPrint('Saved username: ${prefs.getString('username')}');
  debugPrint('Firebase user: ${user?.uid}');
  debugPrint('Email verified: ${user?.emailVerified}');

  await ThemeController.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => userProvider),
        ChangeNotifierProvider(create: (_) => ScheduleProvider()),
        ChangeNotifierProvider<LocationProvider>(lazy: false,create: (context) => LocationProvider(service: LocationService(),userProvider: context.read<UserProvider>())),
        ChangeNotifierProvider(create: (_) => RoomProvider()..load()),
        ChangeNotifierProvider(create: (_) => EventProvider()..load()),
        ChangeNotifierProvider(create: (_) => notificationProvider),
      ],
      child: const SuRoomApp(),
    ),
  );
}

Future<void> _loadUserProfile() async {
  try {
    await UserController.loadIfNeeded();
  } catch (error, stackTrace) {
    debugPrint('Could not load user profile: $error\n$stackTrace');
  }
}

class SuRoomApp extends StatefulWidget {
  const SuRoomApp({super.key});

  @override
  State<SuRoomApp> createState() => _SuRoomAppState();
}

class _SuRoomAppState extends State<SuRoomApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final DeepLinkHandler _deepLinks;
  StreamSubscription<User?>? _authSubscription;

  @override
  void initState() {
    super.initState();

    _deepLinks = DeepLinkHandler(_navigatorKey);
    unawaited(_deepLinks.start());

  _authSubscription = FirebaseAuth.instance.userChanges().listen( (user) {
      if (!mounted) return;
      context.read<RoomProvider>().resetForUser(user?.uid);

      _deepLinks.setAuthenticated(
         user?.emailVerified == true,
      );
 
     context.read<NotificationProvider>().setUser(
       user?.emailVerified == true
           ? user?.uid
           : null,
     );

     if (user == null || !user.emailVerified) {
        UserController.clear();

        context.read<ScheduleProvider>().clear();
     }
     else {
      unawaited(_loadUserProfile());
     }
  },

   onError: (
     Object error,
     StackTrace stackTrace,
   ) {
     debugPrint(
      'Auth state stream error: $error\n$stackTrace',
     );
    },
   );
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    unawaited(_deepLinks.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'SuRoom',
      debugShowCheckedModeBanner: false,
      builder: (context, child) => OfflineBanner(child: child!),

      theme: ThemeData(
        colorSchemeSeed: AppColors.green,
        scaffoldBackgroundColor: AppColors.blueBackground,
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
        '/location_settings': (context) => const LocationScreen(),
        '/club_preferences': (context) => const ClubPreferences(),
      },
    );
  }
}
