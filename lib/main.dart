import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_up/views/login.dart';
import 'package:sign_up/views/profile.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

/// ✅ Save FCM token to backend
Future<void> saveFcmToken(String employeeId, String token) async {
  final response = await http.post(
    Uri.parse('http://10.176.21.109:4000/api/save-token'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'employee_id': employeeId, 'token': token}),
  );

  if (response.statusCode == 200) {
    print("✅ FCM token saved to server");
  } else {
    print("❌ Failed to save FCM token: ${response.body}");
  }
}

// ✅ Background FCM Handler
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("📩 Background Message: ${message.notification?.title}");
}

// ✅ Main function
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  await _initializeLocalNotifications();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.dark,
  ));

  final prefs = await SharedPreferences.getInstance();
  final themePref = prefs.getString('themeMode');
  if (themePref == 'dark') {
    themeNotifier.value = ThemeMode.dark;
  } else {
    themeNotifier.value = ThemeMode.light;
  }

  final token = prefs.getString("token");
  runApp(MyApp(isLoggedIn: token != null));
}

// ✅ Local notification setup
Future<void> _initializeLocalNotifications() async {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const initSettings = InitializationSettings(android: androidSettings);

  await flutterLocalNotificationsPlugin.initialize(initSettings);

  const channel = AndroidNotificationChannel(
    'default_channel',
    'Default Notifications',
    description: 'For basic Firebase notifications',
    importance: Importance.max,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);
}

// ✅ Show local notification
void _showLocalNotification(RemoteMessage message) {
  final data = message.data;

  final title = data['title'] ?? 'New Notification';
  final body = data['body'] ?? '';

  flutterLocalNotificationsPlugin.show(
    0,
    title,
    body,
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'default_channel',
        'Default Notifications',
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    ),
  );
}

class MyApp extends StatefulWidget {
  final bool isLoggedIn;
  const MyApp({super.key, required this.isLoggedIn});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    _setupFCM();
  }

  void _setupFCM() async {
    NotificationSettings settings = await FirebaseMessaging.instance.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print("✅ Notification permission granted");
    }

    String? token = await FirebaseMessaging.instance.getToken();
    print("📱 FCM Token: $token");

    if (token != null) {
      final prefs = await SharedPreferences.getInstance();
      final employeeId = prefs.getString("employee_id");

      if (employeeId != null) {
        await saveFcmToken(employeeId, token);
      } else {
        print("⚠️ Employee ID not found in SharedPreferences");
      }
    }

    // ✅ Foreground messages: Only show if NOT already auto-handled by FCM
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print("📥 Foreground message received");
      if (message.notification == null && message.data.isNotEmpty) {
        _showLocalNotification(message);
      } else {
        print("⚠️ Skipping duplicate notification (already handled by FCM)");
      }
    });

    // ✅ Handle when user taps notification
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print("📲 Notification clicked: ${message.data['title'] ?? message.notification?.title}");
      // Optional: Handle navigation here
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Flutter Demo',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
            useMaterial3: true,
            brightness: Brightness.light,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.deepPurple,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
            brightness: Brightness.dark,
          ),
          themeMode: mode,
          home: widget.isLoggedIn ? const Profile() : const LoginScreen(),
        );
      },
    );
  }
}
