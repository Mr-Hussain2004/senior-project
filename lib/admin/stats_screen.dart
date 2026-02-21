import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';

// 👇 استدعاء الصفحات الأخرى للانتقال إليها
import 'technicians_screen.dart';
import 'jobs_management_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int _totalJobs = 0;
  int _completedJobs = 0;
  int _pendingJobs = 0;
  int _inProgressJobs = 0;
  int _techniciansCount = 0;

  Map<String, int> _techPerformance = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _calculateStats();
  }

  Future<void> _calculateStats() async {
    try {
      // 1. جلب المهام
      var jobsSnapshot =
          await FirebaseFirestore.instance.collection('jobs').get();

      // 2. جلب الفنيين وحساب عددهم
      var usersSnapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .where('role', isEqualTo: 'technician')
              .get();

      int techCount = usersSnapshot.docs.length;

      Map<String, String> techNames = {};
      for (var doc in usersSnapshot.docs) {
        techNames[doc.id] = doc['name'];
      }

      var jobs = jobsSnapshot.docs;
      int total = jobs.length;
      int completed = 0;
      int pending = 0;
      int inProgress = 0;
      Map<String, int> performance = {};

      for (var jobDoc in jobs) {
        var data = jobDoc.data();
        String status = data['status'] ?? 'Pending';
        String? techId = data['technicianId'];

        if (status == 'Completed') {
          completed++;
          if (techId != null) {
            String name = techNames[techId] ?? "غير معروف";
            performance[name] = (performance[name] ?? 0) + 1;
          }
        } else if (status == 'InProgress') {
          inProgress++;
        } else {
          pending++;
        }
      }

      if (mounted) {
        setState(() {
          _totalJobs = total;
          _completedJobs = completed;
          _pendingJobs = pending;
          _inProgressJobs = inProgress;
          _techniciansCount = techCount;
          _techPerformance = performance;
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "📊 لوحة المعلومات (Dashboard)",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 1️⃣ GridView للبطاقات الملونة
                    GridView.count(
                      crossAxisCount: 2,
                      crossAxisSpacing: 15,
                      mainAxisSpacing: 15,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: 1.4,
                      children: [
                        _buildStatCard(
                          "إجمالي الفنيين",
                          _techniciansCount.toString(),
                          Colors.purple,
                          Icons.group,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (c) => const TechniciansScreen(),
                              ),
                            );
                          },
                        ),
                        _buildStatCard(
                          "إجمالي المهام",
                          _totalJobs.toString(),
                          Colors.blue,
                          Icons.folder,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (c) => const JobsManagementScreen(),
                              ),
                            );
                          },
                        ),
                        _buildStatCard(
                          "المهام المكتملة",
                          _completedJobs.toString(),
                          Colors.green,
                          Icons.check_circle,
                        ),
                        _buildStatCard(
                          "جارِ التنفيذ",
                          _inProgressJobs.toString(),
                          Colors.orange,
                          Icons.engineering,
                        ),
                      ],
                    ),

                    const SizedBox(height: 30),
                    const Divider(),
                    const SizedBox(height: 20),

                    // 3️⃣ الرسم البياني لأداء الفنيين
                    const Text(
                      "🏆 أداء الفنيين (المهام المكتملة)",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Container(
                      height: 300,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child:
                          _techPerformance.isEmpty
                              ? const Center(
                                child: Text("لا توجد بيانات كافية"),
                              )
                              : BarChart(
                                BarChartData(
                                  alignment: BarChartAlignment.spaceAround,
                                  maxY:
                                      (_techPerformance.values.isNotEmpty
                                              ? _techPerformance.values.reduce(
                                                (a, b) => a > b ? a : b,
                                              )
                                              : 5)
                                          .toDouble() +
                                      2,
                                  titlesData: FlTitlesData(
                                    show: true,
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (
                                          double value,
                                          TitleMeta meta,
                                        ) {
                                          if (value.toInt() <
                                              _techPerformance.keys.length) {
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                top: 8.0,
                                              ),
                                              child: Text(
                                                _techPerformance.keys.elementAt(
                                                  value.toInt(),
                                                ),
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            );
                                          }
                                          return const Text('');
                                        },
                                      ),
                                    ),
                                    leftTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    topTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                    rightTitles: const AxisTitles(
                                      sideTitles: SideTitles(showTitles: false),
                                    ),
                                  ),
                                  borderData: FlBorderData(show: false),
                                  barGroups:
                                      _techPerformance.entries
                                          .toList()
                                          .asMap()
                                          .entries
                                          .map((entry) {
                                            int index = entry.key;
                                            int value = entry.value.value;
                                            return BarChartGroupData(
                                              x: index,
                                              barRods: [
                                                BarChartRodData(
                                                  toY: value.toDouble(),
                                                  color: Colors.indigo,
                                                  width: 20,
                                                  borderRadius:
                                                      BorderRadius.circular(5),
                                                ),
                                              ],
                                            );
                                          })
                                          .toList(),
                                ),
                              ),
                    ),
                  ],
                ),
              ),
    );
  }

  // دالة بناء الكروت الملونة
  Widget _buildStatCard(
    String title,
    String value,
    Color color,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 30, color: color),
              const SizedBox(height: 5),
              Text(
                value,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                title,
                style: TextStyle(fontSize: 14, color: color.withOpacity(0.8)),
              ),
              if (onTap != null) ...[
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    "عرض التفاصيل",
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
