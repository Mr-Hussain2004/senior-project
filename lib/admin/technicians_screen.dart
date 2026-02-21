import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class TechniciansScreen extends StatefulWidget {
  const TechniciansScreen({super.key});

  @override
  State<TechniciansScreen> createState() => _TechniciansScreenState();
}

class _TechniciansScreenState extends State<TechniciansScreen> {
  // مفاتيح التحكم بالنصوص
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;

  // 1️⃣ دالة إضافة فني
  Future<void> _addTechnician() async {
    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ يرجى تعبئة جميع الحقول المطلوبة")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      FirebaseApp tempApp = await Firebase.initializeApp(
        name: 'temporaryRegister',
        options: Firebase.app().options,
      );

      try {
        UserCredential userCredential = await FirebaseAuth.instanceFor(
          app: tempApp,
        ).createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        String uid = userCredential.user!.uid;

        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'uid': uid,
          'name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'role': 'technician',
          'isActive': true, // مفعل افتراضياً
          'disableReason': null, // لا يوجد سبب تعطيل
          'createdAt': FieldValue.serverTimestamp(),
          'lat': null,
          'lng': null,
          // قيم ابتدائية للتقييم
          'averageRating': 0.0,
          'ratingCount': 0,
          'totalRatingScore': 0.0,
        });

        await tempApp.delete();

        if (!mounted) return;
        Navigator.pop(context);
        _clearFields();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ تم إضافة الفني بنجاح"),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        await tempApp.delete();
        throw e;
      }
    } catch (e) {
      print(e);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("❌ حدث خطأ: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 🛑 2️⃣ دالة إظهار نافذة سبب التعطيل
  void _showDisableDialog(String uid, String techName) {
    final TextEditingController reasonController = TextEditingController();

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              "تعطيل حساب: $techName",
              style: const TextStyle(color: Colors.red),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "الرجاء كتابة سبب التعطيل ليظهر للفني عند محاولة الدخول:",
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: "سبب التعطيل",
                    border: OutlineInputBorder(),
                    hintText: "مثلاً: مخالفة قوانين العمل...",
                  ),
                  maxLines: 3,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("إلغاء"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  if (reasonController.text.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("⚠️ يجب كتابة سبب!")),
                    );
                    return;
                  }

                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .update({
                        'isActive': false,
                        'disableReason': reasonController.text.trim(),
                      });

                  if (mounted) Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("⛔ تم تعطيل الحساب")),
                  );
                },
                child: const Text(
                  "تأكيد التعطيل",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );
  }

  // 🔄 3️⃣ دالة التبديل الذكية
  void _handleStatusChange(String uid, String name, bool currentStatus) async {
    if (currentStatus == true) {
      _showDisableDialog(uid, name);
    } else {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'isActive': true,
        'disableReason': FieldValue.delete(),
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("✅ تم إعادة تفعيل الحساب"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _clearFields() {
    _nameController.clear();
    _emailController.clear();
    _phoneController.clear();
    _passwordController.clear();
  }

  void _showAddDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("إضافة فني جديد 👷"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: "الاسم الكامل",
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: "البريد الإلكتروني",
                      prefixIcon: Icon(Icons.email),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: "رقم الهاتف",
                      prefixIcon: Icon(Icons.phone),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: "كلمة المرور",
                      prefixIcon: Icon(Icons.lock),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("إلغاء"),
              ),
              ElevatedButton(
                onPressed: _isLoading ? null : _addTechnician,
                child:
                    _isLoading
                        ? const CircularProgressIndicator()
                        : const Text("إنشاء الحساب"),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        backgroundColor: Colors.indigo,
        child: const Icon(Icons.add),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "إدارة الفنيين",
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream:
                    FirebaseFirestore.instance
                        .collection('users')
                        .where('role', isEqualTo: 'technician')
                        .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text("لا يوجد فنيين حالياً"));
                  }

                  final technicians = snapshot.data!.docs;

                  return GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 250,
                          childAspectRatio: 0.8,
                          crossAxisSpacing: 15,
                          mainAxisSpacing: 15,
                        ),
                    itemCount: technicians.length,
                    itemBuilder: (context, index) {
                      var tech =
                          technicians[index].data() as Map<String, dynamic>;
                      String uid = technicians[index].id;
                      bool isActive = tech['isActive'] ?? true;

                      // 🌟 استخراج التقييم من البيانات
                      double rating =
                          (tech['averageRating'] as num?)?.toDouble() ?? 0.0;
                      int count = (tech['ratingCount'] as num?)?.toInt() ?? 0;

                      return Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                          side: BorderSide(
                            color: isActive ? Colors.transparent : Colors.red,
                            width: 2,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Align(
                                alignment: Alignment.topLeft,
                                child: InkWell(
                                  onTap: () {
                                    technicians[index].reference.delete();
                                  },
                                  child: const Icon(
                                    Icons.delete,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                ),
                              ),

                              Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 35,
                                    backgroundColor:
                                        isActive
                                            ? Colors.indigo.withOpacity(0.1)
                                            : Colors.red.withOpacity(0.1),
                                    child: Icon(
                                      Icons.person,
                                      size: 40,
                                      color:
                                          isActive ? Colors.indigo : Colors.red,
                                    ),
                                  ),
                                  if (!isActive)
                                    const Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: Icon(
                                        Icons.lock,
                                        color: Colors.red,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),

                              const SizedBox(height: 10),
                              Text(
                                tech['name'] ?? "بدون اسم",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                              ),

                              // 🌟🌟🌟 إضافة شريط النجوم هنا 🌟🌟🌟
                              if (rating > 0)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      "$rating",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const Icon(
                                      Icons.star,
                                      color: Colors.amber,
                                      size: 14,
                                    ),
                                    Text(
                                      " ($count)",
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Text(
                                  "جديد (لا يوجد تقييم)",
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 10,
                                  ),
                                ),

                              // 🌟🌟🌟 نهاية الإضافة 🌟🌟🌟
                              const SizedBox(height: 5),
                              Text(
                                tech['email'] ?? "",
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 11,
                                ),
                                maxLines: 1,
                              ),

                              const Spacer(),

                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    isActive ? "نشط" : "معطل",
                                    style: TextStyle(
                                      fontSize: 12,
                                      color:
                                          isActive ? Colors.green : Colors.red,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Switch(
                                    value: isActive,
                                    activeColor: Colors.green,
                                    inactiveThumbColor: Colors.red,
                                    inactiveTrackColor: Colors.red.shade100,
                                    onChanged:
                                        (val) => _handleStatusChange(
                                          uid,
                                          tech['name'] ?? "الفني",
                                          isActive,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
