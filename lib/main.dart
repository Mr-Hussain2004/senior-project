import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:url_launcher/url_launcher.dart'; // من أجل kIsWeb

// 👇 استدعاء خدمة الموقع التي أنشأناها (تأكد أن الملف موجود في lib/services/)
import 'services/location_service.dart';

// استدعاء الشاشات والمزودات
import 'screens/login_screen.dart';
import 'providers/job_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1️⃣ تهيئة Firebase
  if (kIsWeb) {
    // إعدادات الويب (Web)
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyCWP8RhqyMdGXx33RoNcUpU-s4S4Fq_sMk",
        authDomain: "senior-project-6cb16.firebaseapp.com",
        projectId: "senior-project-6cb16",
        storageBucket: "senior-project-6cb16.firebasestorage.app",
        messagingSenderId: "551139944404",
        appId: "1:551139944404:web:b3b54e5a3e13694ad2d841",
      ),
    );
  } else {
    // إعدادات الموبايل (Android/iOS)
    await Firebase.initializeApp();

    // 🚀 2️⃣ تشغيل خدمة الموقع في الخلفية (فقط للموبايل)
    // هذا السطر هو الذي سيجعل التطبيق يرسل الموقع حتى لو كان مغلقاً
    await initializeService();
  }

  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => JobProvider())],
      child: const TechnicianApp(),
    ),
  );
}

class TechnicianApp extends StatelessWidget {
  const TechnicianApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Technician App',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.grey[100],
      ),
      // 3️⃣ الشاشة الرئيسية هي شاشة تسجيل الدخول
      // هي التي ستوجه المستخدم (أدمن -> داشبورد) أو (فني -> مهام)
      home: const LoginScreen(),
    );
  }
}
