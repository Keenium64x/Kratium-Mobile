import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import '../main.dart';

const API_BASE = 'https://herta-diphyllous-nonsufferably.ngrok-free.dev';

Future<void> initFCMAndRegister() async {
  final firebaseMessaging = FirebaseMessaging.instance;

  await firebaseMessaging.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  final token = await firebaseMessaging.getToken();
  if (token == null) return;

  String platform;
  if (kIsWeb) {
    platform = "web";
  } else {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        platform = "android";
        break;
      case TargetPlatform.iOS:
        platform = "ios";
        break;
      case TargetPlatform.macOS:
        platform = "macos";
        break;
      case TargetPlatform.windows:
        platform = "windows";
        break;
      case TargetPlatform.linux:
        platform = "linux";
        break;
      default:
        platform = "web";
    }
  }

  final jwt = await secureStorage.read(key: 'jwt');
  if (jwt == null) return;

  await http.post(
    Uri.parse('$API_BASE/api/method/kratium.api.register_device'),
    headers: {
      'Content-Type': 'application/json',
      'X-Mobile-Token': jwt,
    },
    body: jsonEncode({
      'token': token,
      'platform': platform,
    }),
  );

  firebaseMessaging.onTokenRefresh.listen((newToken) async {
    await http.post(
      Uri.parse('$API_BASE/api/method/kratium.api.register_device'),
      headers: {
        'Content-Type': 'application/json',
        'X-Mobile-Token': jwt,
      },
      body: jsonEncode({
        'token': newToken,
        'platform': platform,
      }),
    );
  });
}
