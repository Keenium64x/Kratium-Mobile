import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'firebase_options.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:fluttertoast/fluttertoast.dart';

import './pages/Home.dart';
import './pages/Login.dart';

final secureStorage = FlutterSecureStorage();
final navigatorKey = GlobalKey<NavigatorState>();
const API_BASE = 'https://herta-diphyllous-nonsufferably.ngrok-free.dev';

// Auth bootstrap
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final isLoggedIn = await _bootstrapAuth();
  if (isLoggedIn) await _initFCMAndRegister();

  runApp(MyApp(isLoggedIn: isLoggedIn));
}

Future<bool> _bootstrapAuth() async {
  final jwt = await secureStorage.read(key: 'jwt');
  if (jwt == null) return false;

  final parts = jwt.split('.');
  if (parts.length != 3) {
    await secureStorage.delete(key: 'jwt');
    return false;
  }

  final payload = jsonDecode(
    utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
  );
  final exp = payload['exp'];
  if (exp == null) {
    await secureStorage.delete(key: 'jwt');
    return false;
  }

  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  bool revoke = exp <= now;
  final tokenHash = sha256.convert(utf8.encode(jwt)).toString();

  try {
    final res = await http.get(
      Uri.parse('$API_BASE/api/method/kratium.api.mobile_token_exists?token_hash=$tokenHash'),
    );
    final data = jsonDecode(res.body);
    if (data['message']?['ok'] != true) revoke = true;
  } catch (_) {
    revoke = true;
  }

  if (revoke) {
    try {
      await http.post(
        Uri.parse('$API_BASE/api/method/kratium.api.revoke_mobile_token'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'token_hash': tokenHash}),
      );
    } catch (_) {}
    await secureStorage.delete(key: 'jwt');
    return false;
  }

  return true;
}

// Main app
Future<void> _initFCMAndRegister() async {
  final messaging = FirebaseMessaging.instance;
  await messaging.requestPermission(alert: true, badge: true, sound: true);

  final token = await messaging.getToken();
  if (token == null) return;

  String platform;
  if (kIsWeb) {
    platform = 'web';
  } else {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        platform = 'android';
        break;
      case TargetPlatform.iOS:
        platform = 'ios';
        break;
      case TargetPlatform.macOS:
        platform = 'macos';
        break;
      case TargetPlatform.windows:
        platform = 'windows';
        break;
      case TargetPlatform.linux:
        platform = 'linux';
        break;
      default:
        platform = 'web';
    }
  }

  final jwt = await secureStorage.read(key: 'jwt');
  if (jwt == null) return;

  Future<void> register(String fcmToken) async {
    final res = await http.post(
      Uri.parse('$API_BASE/api/method/kratium.api.register_device'),
      headers: {
        'Content-Type': 'application/json',
        'X-Mobile-Token': jwt,
      },
      body: jsonEncode({'token': fcmToken, 'platform': platform}),
    );
    if (res.statusCode >= 400) throw Exception('FCM registration failed: ${res.body}');
  }

  try {
    await register(token);
  } catch (_) {}

  void _handleMessage(RemoteMessage message) {
    final data = message.data;
    final title = data['title'] ?? 'Notification';
    final body = data['body'] ?? '';
    final route = data['route'];

    Fluttertoast.showToast(msg: "$title: $body", toastLength: Toast.LENGTH_LONG);

    if (route != null &&
        route.isNotEmpty &&
        navigatorKey.currentState != null) {
      // Replace stack for login/home
      if (route == '/kratium/login' || route == '/kratium/home') {
        navigatorKey.currentState!.pushNamedAndRemoveUntil(route, (_) => false);
      } else {
        navigatorKey.currentState!.pushNamed(route);
      }
    }
  }

  FirebaseMessaging.onMessage.listen(_handleMessage);
  FirebaseMessaging.onMessageOpenedApp.listen(_handleMessage);
  FirebaseMessaging.instance.getInitialMessage().then((msg) {
    if (msg != null) _handleMessage(msg);
  });

  messaging.onTokenRefresh.listen((newToken) async {
    try {
      await register(newToken);
    } catch (_) {}
  });
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  const MyApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      initialRoute: '/kratium/login',
      onGenerateRoute: (settings) {
        final routes = {
          '/kratium/login': (context) => FutureBuilder(
            future: secureStorage.read(key: 'jwt'),
            builder: (context, snapshot) {
              final loggedIn = snapshot.data != null;
              return loggedIn ? const HomePage() : const LoginPage();
            },
          ),
          '/kratium/home': (context) => FutureBuilder(
            future: secureStorage.read(key: 'jwt'),
            builder: (context, snapshot) {
              final loggedIn = snapshot.data != null;
              return loggedIn ? const HomePage() : const LoginPage();
            },
          ),
        };

        final builder = routes[settings.name];
        if (builder != null) {
          return MaterialPageRoute(builder: builder, settings: settings);
        }
        // Other routes push normally
        return MaterialPageRoute(
          builder: (context) => Scaffold(
            body: Center(child: Text('Route ${settings.name} not found')),
          ),
          settings: settings,
        );
      },
    );
  }
}