import 'dart:async'; // 👈 مكتبة ضرورية
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../providers/job_provider.dart';
import '../models/job.dart';
import 'job_detail_screen.dart';
import 'profile_tab.dart';
import 'TechnicianHistoryScreen.dart';

class JobListPage extends StatefulWidget {
  final String currentTechnicianId;
  const JobListPage({super.key, required this.currentTechnicianId});

  @override
  State<JobListPage> createState() => _JobListPageState();
}

class _JobListPageState extends State<JobListPage> {
  int _currentIndex = 0;
  String _searchQuery = "";
  Map<String, dynamic>? _userData;
  bool _isUserLoading = true;

  // 📡 متغير التحكم في تتبع الموقع
  StreamSubscription<Position>? _positionStreamSubscription;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _saveDeviceToken();

    // 👇 تشغيل التتبع المستمر (بدلاً من المرة الواحدة)
    _startLiveLocationUpdates();

    // كود الإشعارات
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "${message.notification?.title}\n${message.notification?.body}",
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'تحديث',
              textColor: Colors.white,
              onPressed: () {
                Provider.of<JobProvider>(
                  context,
                  listen: false,
                ).fetchJobs(widget.currentTechnicianId);
              },
            ),
          ),
        );
        Provider.of<JobProvider>(
          context,
          listen: false,
        ).fetchJobs(widget.currentTechnicianId);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<JobProvider>(
        context,
        listen: false,
      ).fetchJobs(widget.currentTechnicianId);
    });
  }

  // 🛑 إيقاف التتبع عند إغلاق الصفحة
  @override
  void dispose() {
    _positionStreamSubscription?.cancel();
    super.dispose();
  }

  // 📍 دالة التتبع الحي (الحل للمشكلة)
  void _startLiveLocationUpdates() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    // إعدادات الدقة: تحديث كل 10 أمتار
    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    // الاستماع للتحركات
    _positionStreamSubscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen((Position position) {
      print("📍 الموقع يتحرك: ${position.latitude}, ${position.longitude}");

      // تحديث الفايربيس فوراً
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.currentTechnicianId)
          .update({
            'lat': position.latitude,
            'lng': position.longitude,
            'lastUpdated': FieldValue.serverTimestamp(),
          });
    });
  }

  // 🔔 حفظ التوكن (كما هو)
  Future<void> _saveDeviceToken() async {
    try {
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        String? token = await messaging.getToken();
        if (token != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.currentTechnicianId)
              .update({
                'fcmToken': token,
                'lastTokenUpdate': FieldValue.serverTimestamp(),
              });
        }
      }
    } catch (e) {
      print("Error saving token: $e");
    }
  }

  // جلب بيانات المستخدم (كما هو)
  Future<void> _fetchUserData() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(widget.currentTechnicianId)
              .get();
      if (mounted) {
        setState(() {
          _userData = doc.data();
          _isUserLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isUserLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<JobProvider>(
      builder: (context, jobProvider, child) {
        final allJobs = jobProvider.jobs;
        final activeJobs =
            allJobs.where((j) => j.status != 'Completed').toList();

        final List<Widget> pages = [
          _buildJobsView(activeJobs, jobProvider.isLoading),
          const TechnicianHistoryScreen(),
          _isUserLoading
              ? const Center(child: CircularProgressIndicator())
              : ProfileTab(userData: _userData, jobs: allJobs),
        ];

        return Scaffold(
          body: pages[_currentIndex],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            selectedItemColor: Colors.indigo,
            unselectedItemColor: Colors.grey,
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.handyman_outlined),
                activeIcon: Icon(Icons.handyman),
                label: "المهام الحالية",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.history_outlined),
                activeIcon: Icon(Icons.history),
                label: "السجل",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_outline),
                activeIcon: Icon(Icons.person),
                label: "حسابي",
              ),
            ],
          ),
        );
      },
    );
  }

  // واجهة عرض المهام (كما هي)
  Widget _buildJobsView(List<Job> ignoredOldList, bool ignoredLoading) {
    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('jobs')
              .where('technicianId', isEqualTo: widget.currentTechnicianId)
              .orderBy('createdAt', descending: true)
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return Center(child: Text("خطأ: ${snapshot.error}"));
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.work_off, size: 60, color: Colors.grey[400]),
                Text("لا توجد مهام حالياً"),
              ],
            ),
          );
        }

        var jobs =
            snapshot.data!.docs.map((doc) {
              var data = doc.data() as Map<String, dynamic>;
              data['id'] = doc.id;
              return Job.fromMap(data, doc.id);
            }).toList();

        final filteredJobs =
            jobs.where((job) {
              final query = _searchQuery.toLowerCase();
              bool matchesSearch =
                  job.title.toLowerCase().contains(query) ||
                  job.customerName.toLowerCase().contains(query);

              // ✅ الشرط الجديد: التأكد من أن المهمة ليست مكتملة
              bool isNotCompleted = job.status != 'Completed';

              // إرجاع المهمة فقط إذا كانت تطابق البحث وليست مكتملة
              return matchesSearch && isNotCompleted;
            }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text("المهام المسندة (مباشر) 🔴"),
            centerTitle: true,
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: "بحث...",
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.85,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: filteredJobs.length,
                  itemBuilder:
                      (context, index) =>
                          _buildJobCard(context, filteredJobs[index]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildJobCard(BuildContext context, Job job) {
    Color statusColor =
        job.status == "InProgress" ? Colors.blue : Colors.orange;
    String statusText =
        job.status == "InProgress" ? "جار العمل" : "قيد الانتظار";

    return GestureDetector(
      onTap:
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => JobDetailScreen(job: job)),
          ),
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(Icons.handyman, color: statusColor, size: 28),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                job.title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(Icons.person, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      job.customerName,
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.indigo,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Text(
                    "بدء / متابعة",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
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
