import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Ghar walon ke phone par emergency notification.
final _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;

Future<void> initNotify() async {
  if (_ready || kIsWeb) return;
  await _plugin.initialize(settings: const InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  ));
  _ready = true;
}

/// Android 13+ par notification ki ijazat. Onboarding ke aakhir mein poochi jati hai.
Future<void> askNotifyPermission() async {
  if (kIsWeb) return;
  await initNotify();
  await _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
}

const _details = NotificationDetails(
  android: AndroidNotificationDetails(
    'emergency', 'Emergency alerts',
    channelDescription: 'Jin ka aap khayal rakhte hain un ke khatre ki ittila',
    importance: Importance.max, priority: Priority.high, category: AndroidNotificationCategory.alarm,
    color: Color(0xFFD64545), colorized: true,
  ),
);

Future<void> showAlert(String title, String body, int id) async {
  if (kIsWeb) return;
  await initNotify();
  await _plugin.show(id: id, title: title, body: body, notificationDetails: _details);
}
