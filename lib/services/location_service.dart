import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

// هذه الدالة هي التي تشغل الخدمة
Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  // إعداد الإشعارات (مطلوب للأندرويد)
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'my_foreground', // id
    'MY FOREGROUND SERVICE', // title
    description: 'This channel is used for important notifications.',
    importance: Importance.low,
  );

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart, // الدالة التي ستعمل في الخلفية
      autoStart: true, // التشغيل التلقائي
      isForegroundMode: true,
      notificationChannelId: 'my_foreground',
      initialNotificationTitle: 'تطبيق الفني يعمل',
      initialNotificationContent: 'جاري تحديث الموقع...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
      onBackground: onStartBackground,
    ),
  );
}

// دالة iOS (مطلوبة للبروتوكول)
@pragma('vm:entry-point')
Future<bool> onStartBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  return true;
}

// 🚀 المحرك الرئيسي: ما يحدث في الخلفية
@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized(); // مهم جداً للفايربيس

  // يجب تهيئة فايربيس داخل الخدمة لأنها عملية منفصلة
  await Firebase.initializeApp();

  if (service is AndroidServiceInstance) {
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });
    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  // ⏱️ مؤقت يعمل كل 30 ثانية لتحديث الموقع
  Timer.periodic(const Duration(seconds: 30), (timer) async {
    if (FirebaseAuth.instance.currentUser == null)
      return; // تأكد أن المستخدم مسجل دخول

    String userId = FirebaseAuth.instance.currentUser!.uid;

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      print(
        "📍 Background Location: ${position.latitude}, ${position.longitude}",
      );

      // تحديث الفايربيس
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'lat': position.latitude,
        'lng': position.longitude,
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      // تحديث نص الإشعار (اختياري)
      if (service is AndroidServiceInstance) {
        service.setForegroundNotificationInfo(
          title: "تطبيق الفني نشط",
          content: "آخر تحديث: ${DateTime.now().hour}:${DateTime.now().minute}",
        );
      }
    } catch (e) {
      print("Error sending location: $e");
    }
  });
}
