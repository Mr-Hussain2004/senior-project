import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; // 👈 مهم لتسجيل الخروج
import '../models/job.dart';
import 'login_screen.dart';
import 'job_status_list_screen.dart';

class ProfileTab extends StatelessWidget {
  // 1. غيرنا النوع ليستقبل البيانات الخام من فايربيس
  final Map<String, dynamic>? userData;
  final List<Job> jobs;

  const ProfileTab({super.key, required this.userData, required this.jobs});

  @override
  Widget build(BuildContext context) {
    // 2. استخراج البيانات بأمان (مع قيم افتراضية إذا كانت فارغة)
    final String name = userData?['name'] ?? "مستخدم";
    final String jobTitle = userData?['jobTitle'] ?? "فني";
    final String phone = userData?['phone'] ?? "---";
    final String email = userData?['email'] ?? "---";
    final String branch = userData?['branch'] ?? "---";
    final String uid =
        FirebaseAuth.instance.currentUser?.uid.substring(0, 5) ?? "---";

    // 🌟 استخراج التقييم (الجديد)
    // إذا لم يوجد تقييم بعد، نضع 0.0
    final double rating =
        (userData?['averageRating'] as num?)?.toDouble() ?? 0.0;
    final int ratingCount = (userData?['ratingCount'] as num?)?.toInt() ?? 0;

    // تصفية القوائم
    final completedJobs = jobs.where((j) => j.status == "Completed").toList();
    final pendingJobs = jobs.where((j) => j.status != "Completed").toList();

    return SingleChildScrollView(
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 60, bottom: 30),
            decoration: const BoxDecoration(
              color: Colors.indigo,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white,
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : "?",
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.bold,
                      color: Colors.indigo,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                // 🌟 عرض النجوم تحت الاسم مباشرة إذا كان هناك تقييم
                if (rating > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "$rating",
                        style: const TextStyle(
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const Icon(Icons.star, color: Colors.amber, size: 20),
                    ],
                  ),
                Text(
                  jobTitle,
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // بطاقات الإحصائيات
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _buildStatCard(
                  context,
                  label: "مكتملة",
                  value: completedJobs.length.toString(),
                  color: Colors.green,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => JobStatusListScreen(
                              title: "المهام المكتملة",
                              jobs: completedJobs,
                            ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),
                _buildStatCard(
                  context,
                  label: "قيد الانتظار",
                  value: pendingJobs.length.toString(),
                  color: Colors.orange,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => JobStatusListScreen(
                              title: "مهام قيد الانتظار",
                              jobs: pendingJobs,
                            ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),

                // 🌟 بطاقة التقييم (المعدلة لتعرض القيم الحقيقية)
                _buildStatCard(
                  context,
                  label: "($ratingCount تقييم)", // عرض عدد التقييمات
                  value: "$rating ⭐", // عرض المعدل
                  color: Colors.blue,
                  onTap: () {},
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // معلومات المستخدم
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                _buildInfoTile(Icons.phone, "رقم الهاتف", phone),
                _buildInfoTile(Icons.email, "البريد الإلكتروني", email),
                _buildInfoTile(Icons.location_city, "الفرع", branch),
                _buildInfoTile(Icons.badge, "الرقم التعريفي", uid),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // زر تسجيل الخروج
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade50,
                  foregroundColor: Colors.red,
                  elevation: 0,
                ),
                onPressed: () async {
                  // 3. تسجيل الخروج الفعلي من فايربيس
                  await FirebaseAuth.instance.signOut();

                  if (context.mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                  }
                },
                icon: const Icon(Icons.logout),
                label: const Text("تسجيل الخروج"),
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 5),
              Text(label, style: TextStyle(fontSize: 12, color: color)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String title, String subtitle) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.grey[50],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        leading: Icon(icon, color: Colors.indigo),
        title: Text(
          title,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
