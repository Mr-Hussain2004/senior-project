import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screens/login_screen.dart';

// 👇 استدعاء جميع الصفحات
import 'stats_screen.dart'; // 0. الإحصائيات (الرئيسية)
import 'technicians_screen.dart'; // 1. قائمة الفنيين
import 'jobs_management_screen.dart'; // 2. إدارة المهام
import 'live_map_screen.dart'; // 3. الخريطة الحية
import 'admin_profile_screen.dart'; // 5. البروفايل (حسابي)
// ✅ استدعاء صفحة التقارير الجديدة
import 'package:senior/screens/reports_screen.dart'; // 4. التقارير

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _selectedIndex = 0; // لتحديد الصفحة الحالية

  // 📋 ترتيب الصفحات في القائمة (تم إضافة ReportsScreen)
  final List<Widget> _pages = [
    const StatsScreen(), // Index 0: لوحة المعلومات
    const TechniciansScreen(), // Index 1: الفنيين
    const JobsManagementScreen(), // Index 2: المهام
    const LiveMapScreen(), // Index 3: الخريطة
    const ReportsScreen(), // ✅ Index 4: التقارير (جديد)
    const AdminProfileScreen(), // Index 5: البروفايل
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[200],

      // 1️⃣ الشريط العلوي (AppBar)
      appBar: AppBar(
        title: const Text(
          "لوحة تحكم المدير",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "تسجيل الخروج",
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (!mounted) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            },
          ),
        ],
      ),

      body: Row(
        children: [
          // 2️⃣ القائمة الجانبية (Sidebar)
          Container(
            width: 250,
            color: Colors.white,
            child: Column(
              children: [
                // رأس القائمة (شعار أو أيقونة)
                Container(
                  height: 100,
                  width: double.infinity,
                  color: Colors.indigo.shade50,
                  child: const Center(
                    child: Icon(
                      Icons.admin_panel_settings,
                      size: 50,
                      color: Colors.indigo,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // عناصر القائمة
                _buildMenuItem(
                  0,
                  "لوحة المعلومات (Dashboard)",
                  Icons.dashboard,
                ),
                _buildMenuItem(1, "قائمة الفنيين (Technicians)", Icons.people),
                _buildMenuItem(2, "إدارة المهام (Jobs)", Icons.work),
                _buildMenuItem(3, "الخريطة الحية (Map)", Icons.map),

                // ✅ زر التقارير الجديد
                _buildMenuItem(4, "التقارير (Reports)", Icons.bar_chart),

                const Divider(), // خط فاصل
                // تم تغيير الاندكس إلى 5 لأننا أضفنا صفحة قبله
                _buildMenuItem(5, "حسابي (Profile)", Icons.person),
              ],
            ),
          ),

          // 3️⃣ المحتوى المتغير (الصفحات)
          Expanded(
            child: Container(
              color: Colors.grey[100], // لون خلفية للصفحة
              // هنا نعرض الصفحة المختارة من القائمة
              child: _pages[_selectedIndex],
            ),
          ),
        ],
      ),
    );
  }

  // تصميم زر القائمة الجانبية (نفس الدالة السابقة تماماً)
  Widget _buildMenuItem(int index, String title, IconData icon) {
    bool isSelected = _selectedIndex == index;
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 2,
      ), // مسافة صغيرة بين الأزرار
      decoration: BoxDecoration(
        color: isSelected ? Colors.indigo.withOpacity(0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? Colors.indigo : Colors.grey[600],
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.indigo : Colors.grey[800],
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 14,
          ),
        ),
        onTap: () => setState(() => _selectedIndex = index),
      ),
    );
  }
}
