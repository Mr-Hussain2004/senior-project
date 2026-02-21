import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ✅ 1. استدعاء شاشة المدير
import '../admin/admin_dashboard.dart';
// ✅ 2. استدعاء شاشة الفني (تمت إضافتها)
import 'job_list_page.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  Future<void> _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ الرجاء إدخال البريد وكلمة المرور")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1️⃣ محاولة تسجيل الدخول
      UserCredential userCredential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

      // 2️⃣ جلب بيانات المستخدم من Firestore للتحقق من دوره وحالته
      DocumentSnapshot userDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userCredential.user!.uid)
              .get();

      if (userDoc.exists) {
        var userData = userDoc.data() as Map<String, dynamic>;
        String role = userData['role'];

        // 🔥 3️⃣ التحقق من الحظر (isActive)
        bool isActive = userData['isActive'] ?? true;

        if (!isActive) {
          // ⛔ الحساب معطل!
          String reason =
              userData['disableReason'] ?? "تم إيقاف حسابك لمخالفة الشروط.";

          // طرد المستخدم فوراً
          await FirebaseAuth.instance.signOut();

          if (!mounted) return;

          // عرض رسالة الطرد
          showDialog(
            context: context,
            barrierDismissible: false,
            builder:
                (ctx) => AlertDialog(
                  title: const Row(
                    children: [
                      Icon(Icons.block, color: Colors.red),
                      SizedBox(width: 10),
                      Text("حسابك معطل", style: TextStyle(color: Colors.red)),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("للأسف، لا يمكنك الدخول لهذا الحساب."),
                      const SizedBox(height: 10),
                      const Text(
                        "السبب:",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          reason,
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        "يرجى مراجعة الإدارة.",
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        "حسناً",
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
          );

          setState(() => _isLoading = false);
          return; // ⛔ توقف هنا ولا تكمل
        }

        // ✅ 4️⃣ التوجيه حسب الدور (تم الإصلاح هنا)
        if (!mounted) return;

        if (role == 'admin') {
          // توجيه المدير
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const AdminDashboard()),
          );
        } else if (role == 'technician') {
          // ✅ توجيه الفني إلى قائمة المهام (تم تفعيل الكود)
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder:
                  (context) => JobListPage(
                    currentTechnicianId:
                        userCredential.user!.uid, // ✅ هذا هو الحل
                  ),
            ),
          );

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("✅ أهلاً بك أيها الفني!"),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text("⚠️ دور غير معروف")));
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("⚠️ بيانات المستخدم غير موجودة!")),
        );
      }
    } on FirebaseAuthException catch (e) {
      String message = "حدث خطأ في تسجيل الدخول";
      if (e.code == 'user-not-found') message = "المستخدم غير موجود";
      if (e.code == 'wrong-password') message = "كلمة المرور خاطئة";

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("❌ $message")));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("خطأ: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo.shade50,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // الشعار
              const Icon(Icons.handyman, size: 80, color: Colors.indigo),
              const SizedBox(height: 20),
              const Text(
                "تسجيل الدخول",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
              const SizedBox(height: 40),

              // الحقول
              TextField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: "البريد الإلكتروني",
                  prefixIcon: const Icon(Icons.email),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: "كلمة المرور",
                  prefixIcon: const Icon(Icons.lock),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 30),

              // زر الدخول
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 5,
                  ),
                  child:
                      _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text(
                            "دخول",
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
