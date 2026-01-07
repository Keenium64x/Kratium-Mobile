import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_messaging/firebase_messaging.dart';
import '../main.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? jwt;
  String? fcmToken;
  String? user;

  final titleController = TextEditingController(text: 'Dev Test');
  final bodyController =
  TextEditingController(text: 'Notification triggered from Home');

  bool sending = false;
  String? error;
  String? success;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final storedJwt = await secureStorage.read(key: 'jwt');
    final token = await FirebaseMessaging.instance.getToken();

    String? parsedUser;
    if (storedJwt != null) {
      final parts = storedJwt.split('.');
      if (parts.length == 3) {
        final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
        );
        parsedUser = payload['sub'] ?? payload['user'];
      }
    }

    setState(() {
      jwt = storedJwt;
      fcmToken = token;
      user = parsedUser;
    });
  }

  Future<void> sendNotification() async {
    if (jwt == null || user == null) return;

    setState(() {
      sending = true;
      error = null;
      success = null;
    });

    await Future.delayed(const Duration(seconds: 4));

    try {
      final res = await http.post(
        Uri.parse(
          'https://herta-diphyllous-nonsufferably.ngrok-free.dev/api/method/kratium.api.send_notification',
        ),
        headers: {
          'Content-Type': 'application/json',
          'X-Mobile-Token': jwt!,
        },
        body: jsonEncode({
          'user': user,
          'title': titleController.text.trim(),
          'body': bodyController.text.trim(),
          'data': {'route': '/kratium/gantt'},
        }),
      );

      final data = jsonDecode(res.body);

      if (res.statusCode == 200) {
        setState(() {
          success = 'Notification enqueued';
        });
      } else {
        setState(() {
          error = data['exception'] ?? 'Failed to send notification';
        });
      }
    } catch (_) {
      setState(() {
        error = 'Network error';
      });
    }

    setState(() => sending = false);
  }

  Widget _card(String title, String value) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            SelectableText(value, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home (Dev)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            if (user != null) _card('Logged in user', user!),
            if (jwt != null) _card('JWT', jwt!),
            if (fcmToken != null) _card('FCM Token', fcmToken!),

            const SizedBox(height: 16),

            TextField(
              controller: titleController,
              decoration:
              const InputDecoration(labelText: 'Notification title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyController,
              decoration:
              const InputDecoration(labelText: 'Notification body'),
            ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: sending ? null : sendNotification,
              child: sending
                  ? const CircularProgressIndicator()
                  : const Text('Send Notification (4s delay)'),
            ),

            if (success != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(success!,
                    style: const TextStyle(color: Colors.green)),
              ),

            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!,
                    style: const TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    );
  }
}