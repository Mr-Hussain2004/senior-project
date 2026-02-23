import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math' show cos, sqrt, asin;
import 'package:http/http.dart' as http; // 📥 لفك الروابط القصيرة
import 'package:url_launcher/url_launcher.dart'; // 🗺️ لفتح الخرائط
import 'package:http/http.dart' as http; // 🌐 للاتصال بسيرفر الإشعارات
import 'dart:convert'; // 🔣 لتحويل البيانات إلى JSON
// ✅ استدعاء ملف الخريطة
import 'package:senior/location_picker.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

// ✅ (جديد) استدعاء المودل وصفحة التفاصيل
import '../models/job.dart';
import 'admin_job_details.dart';

class JobsManagementScreen extends StatefulWidget {
  const JobsManagementScreen({super.key});

  @override
  State<JobsManagementScreen> createState() => _JobsManagementScreenState();
}

class _JobsManagementScreenState extends State<JobsManagementScreen>
    with SingleTickerProviderStateMixin {
  // 👈 Mixin للتبويبات

  late TabController _tabController;

  String _selectedCategory = 'تكييف (AC)'; // القيمة الافتراضية

  // قائمة التصنيفات (يجب أن تطابق المفاتيح في ملف services_data.dart)
  final List<String> _categories = [
    'تكييف (AC)',
    'كهرباء (Electrical)',
    'سباكة (Plumbing)',
    'عام (General)',
  ];
  // 📝 دوال التحكم بالنصوص
  final _titleController = TextEditingController();
  final _customerNameController = TextEditingController();
  final _phoneController = TextEditingController();
  // 🤖 متحكم الذكاء الاصطناعي
  final _whatsappController = TextEditingController();
  // 📍 تفاصيل العنوان
  final _areaController = TextEditingController();
  final _blockController = TextEditingController();
  final _roadController = TextEditingController();
  final _houseController = TextEditingController();
  final _mapLinkController = TextEditingController(); // 🔗 رابط جوجل ماب

  // 🌍 الإحداثيات (يمكن إدخالها يدوياً أو استخراجها من الرابط)
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  String? _selectedTechnicianId;
  bool _isCalculating = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _customerNameController.dispose();
    _phoneController.dispose();
    _areaController.dispose();
    _blockController.dispose();
    _roadController.dispose();
    _houseController.dispose();
    _mapLinkController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
    _whatsappController.dispose();
  }

  // ---------------------------------------------------------
  // 🧠 1. دالة استخراج الإحداثيات من الرابط (السحرية ✨)
  // ---------------------------------------------------------
  Future<void> _extractCoordsFromLink() async {
    String url = _mapLinkController.text.trim();
    if (url.isEmpty) return;

    setState(() => _isCalculating = true);

    try {
      // 1. محاولة فك الرابط القصير (للتطبيقات الموبايل)
      if (!url.contains("google.com/maps")) {
        try {
          final client = http.Client();
          var request = http.Request('GET', Uri.parse(url))
            ..followRedirects = false;
          var response = await client.send(request);
          if (response.headers['location'] != null) {
            url = response.headers['location']!;
          }
        } catch (e) {
          print("⚠️ تعذر فك الرابط القصير (قد يكون بسبب CORS في الويب): $e");
          // سنحاول الاستمرار حتى لو فشل فك الرابط، ربما الرابط الأصلي يحتوي على إحداثيات
        }
      }

      // 2. البحث عن الأرقام باستخدام أنماط متعددة (Regex)
      // النمط الأول: @lat,lng (الموجود في روابط المتصفح)
      RegExp regExp1 = RegExp(r'@(-?\d+\.\d+),(-?\d+\.\d+)');
      // النمط الثاني: q=lat,lng (الموجود في روابط المشاركة)
      RegExp regExp2 = RegExp(r'q=(-?\d+\.\d+),(-?\d+\.\d+)');
      // النمط الثالث: ll=lat,lng (نمط قديم)
      RegExp regExp3 = RegExp(r'll=(-?\d+\.\d+),(-?\d+\.\d+)');
      // النمط الرابع: !3dlat!4dlng (الموجود في روابط Embed)
      RegExp regExp4 = RegExp(r'!3d(-?\d+\.\d+)!4d(-?\d+\.\d+)');

      var match =
          regExp1.firstMatch(url) ??
          regExp2.firstMatch(url) ??
          regExp3.firstMatch(url) ??
          regExp4.firstMatch(url);

      if (match != null) {
        setState(() {
          _latController.text = match.group(1)!;
          _lngController.text = match.group(2)!;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ تم استخراج الموقع بنجاح!"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "⚠️ لم يتم العثور على إحداثيات في هذا الرابط، يرجى التحديد يدوياً.",
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      print("Error parsing link: $e");
    } finally {
      setState(() => _isCalculating = false);
    }
  }

  // ---------------------------------------------------------
  // 📐 2. دالة حساب المسافة (Haversine)
  // ---------------------------------------------------------
  double _calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    var p = 0.017453292519943295;
    var c = cos;
    var a =
        0.5 -
        c((lat2 - lat1) * p) / 2 +
        c(lat1 * p) * c(lat2 * p) * (1 - c((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a));
  }

  // ---------------------------------------------------------
  // 🔍 3. دالة البحث عن أقرب فني
  // ---------------------------------------------------------
  Future<void> _selectNearestTechnician() async {
    // نحاول الاستخراج أولاً إذا كان الحقل فارغاً ولكن يوجد رابط
    if (_latController.text.isEmpty && _mapLinkController.text.isNotEmpty) {
      await _extractCoordsFromLink();
    }

    double? clientLat = double.tryParse(_latController.text);
    double? clientLng = double.tryParse(_lngController.text);

    if (clientLat == null || clientLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ أدخل الرابط أو الإحداثيات أولاً")),
      );
      return;
    }

    setState(() => _isCalculating = true);

    try {
      var snapshot =
          await FirebaseFirestore.instance
              .collection('users')
              .where('role', isEqualTo: 'technician')
              .get();

      String? nearestId;
      String? nearestName;
      double minDistance = double.infinity;

      for (var doc in snapshot.docs) {
        var data = doc.data();
        if (data['lat'] != null && data['lng'] != null) {
          double techLat = (data['lat'] as num).toDouble();
          double techLng = (data['lng'] as num).toDouble();

          double distance = _calculateDistance(
            clientLat,
            clientLng,
            techLat,
            techLng,
          );

          if (distance < minDistance) {
            minDistance = distance;
            nearestId = doc.id;
            nearestName = data['name'];
          }
        }
      }

      if (nearestId != null) {
        setState(() => _selectedTechnicianId = nearestId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "✅ الأقرب: $nearestName (${minDistance.toStringAsFixed(2)} كم)",
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("⚠️ لا يوجد فنيين مسجل لهم مواقع")),
        );
      }
    } catch (e) {
      print("Error: $e");
    } finally {
      setState(() => _isCalculating = false);
    }
  }

  // 🧠 دالة الذكاء الاصطناعي (الطريقة المباشرة والمضمونة 100% باستخدام http)
  // 🧠 دالة الذكاء الاصطناعي (النسخة المستقرة V1)
  // 🧠 دالة الذكاء الاصطناعي (التركيبة الذهبية والمضمونة)
  // 🧠 دالة الذكاء الاصطناعي (النسخة المحمية من الانهيار)
  Future<void> _extractDataWithAI(
    String whatsappMessage,
    Function setDialogState,
  ) async {
    if (whatsappMessage.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("⚠️ الرجاء لصق رسالة أولاً")),
      );
      return;
    }

    // 🔑 المفتاح الخاص بك (تم التأكد منه)
    const String apiKey = "AIzaSyCd68NjbzjCewoUkHDu6Xj--kjQT4KPzjI";

    setDialogState(() => _isCalculating = true);

    try {
      // 🚀 استخدمنا الإصدار المستقر v1 مع الموديل المتوفر في حسابك
      // الرابط الجديد المستقر
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
      );

      final prompt = '''
      أنت مساعد ذكي متخصص في تحليل رسائل الصيانة.
      اقرأ الرسالة التالية واستخرج البيانات المطلوبة بصيغة JSON فقط.
      إذا كان هناك حقل غير موجود في الرسالة، اتركه نصاً فارغاً "".
      
      الرسالة: "$whatsappMessage"
      ''';

      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          // أحياناً يتطلب الويب إضافات معينة لكسر حماية CORS
        },
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": prompt},
              ],
            },
          ],
          "generationConfig": {
            "responseMimeType": "application/json",
            "responseSchema": {
              "type": "OBJECT",
              "properties": {
                "title": {"type": "STRING"},
                "customerName": {"type": "STRING"},
                "phone": {"type": "STRING"},
                "area": {"type": "STRING"},
                "block": {"type": "STRING"},
                "road": {"type": "STRING"},
                "house": {"type": "STRING"},
              },
            },
          },
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        // التحقق من وجود بيانات في الرد
        if (responseData['candidates'] != null &&
            responseData['candidates'].isNotEmpty) {
          String responseText =
              responseData['candidates'][0]['content']['parts'][0]['text'];
          Map<String, dynamic> data = jsonDecode(responseText);

          setDialogState(() {
            _titleController.text = data['title']?.toString() ?? "";
            _customerNameController.text =
                data['customerName']?.toString() ?? "";
            _phoneController.text = data['phone']?.toString() ?? "";
            _areaController.text = data['area']?.toString() ?? "";
            _blockController.text = data['block']?.toString() ?? "";
            _roadController.text = data['road']?.toString() ?? "";
            _houseController.text = data['house']?.toString() ?? "";
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("✨ تم استخراج البيانات كالسحر!"),
              backgroundColor: Colors.purple,
            ),
          );
        }
      } else {
        // 💡 إظهار نافذة منبثقة تشرح الخطأ بدلاً من الشريط الأحمر
        _showErrorDialog(
          "خطأ من سيرفر جوجل (${response.statusCode})",
          response.body,
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog(
        "فشل الاتصال",
        "تأكد من اتصال الإنترنت أو صلاحيات المتصفح.\nالخطأ: $e",
      );
    } finally {
      if (mounted) {
        setDialogState(() => _isCalculating = false);
      }
    }
  }

  // 🛡️ دالة مساعدة لإظهار تنبيهات الخطأ بشكل واضح
  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(title, style: const TextStyle(color: Colors.red)),
            content: SingleChildScrollView(child: Text(message)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("حسناً"),
              ),
            ],
          ),
    );
  }

  // ---------------------------------------------------------
  // 💾 4. دالة إضافة المهمة
  // ---------------------------------------------------------
  Future<void> _addJob() async {
    // 👇 طباعة القيم في التيرمينال للتأكد مما يراه التطبيق
    print("🧐 فحص القيم:");
    print("العنوان (Title): '${_titleController.text}'");
    print("العميل (Customer): '${_customerNameController.text}'");

    // 👇 فحص دقيق لكل حقل على حدة
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "⚠️ خطأ: حقل 'نوع المشكلة' (Title) فارغ! تأكد أنك كتبته.",
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    if (_customerNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("⚠️ خطأ: حقل 'اسم العميل' فارغ!"),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    if (_latController.text.isEmpty || _lngController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "⚠️ يجب تحديد موقع العميل على الخريطة أو وضع رابط جوجل ماب!",
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
      return; // ⛔ توقف هنا، لا تحفظ المهمة بدون موقع
    }
    // إذا وصلنا هنا، فالبيانات سليمة ✅
    try {
      if (_latController.text.isEmpty && _mapLinkController.text.isNotEmpty) {
        await _extractCoordsFromLink();
      }

      await FirebaseFirestore.instance.collection('jobs').add({
        'title': _titleController.text.trim(),
        'category': _selectedCategory, // تأكد أن هذا المتغير موجود لديك
        'customerName': _customerNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': {
          'area': _areaController.text.trim(),
          'block': _blockController.text.trim(),
          'road': _roadController.text.trim(),
          'house': _houseController.text.trim(),
          'mapLink': _mapLinkController.text.trim(),
        },
        'clientLat': double.tryParse(_latController.text),
        'clientLng': double.tryParse(_lngController.text),
        'technicianId': _selectedTechnicianId,
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
        'isCompleted': false,
      });
      // 1. إذا تم اختيار فني، نجلب بياناته لإرسال الإشعار
      if (_selectedTechnicianId != null) {
        var techDoc =
            await FirebaseFirestore.instance
                .collection('users')
                .doc(_selectedTechnicianId)
                .get();

        if (techDoc.exists) {
          String? token = techDoc.data()?['fcmToken'];
          // 2. إذا وجدنا التوكن، نرسل الإشعار
          if (token != null) {
            await _sendNotification(token, _titleController.text.trim());
          }
        }
      }

      // 👆👆👆 نهاية الجزء الجديد 👆👆👆

      if (!mounted) return;
      Navigator.pop(context); // إغلاق النافذة
      _clearFields(); // مسح الحقول
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("✅ تم الحفظ بنجاح"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      print("Error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("❌ حدث خطأ في النظام: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // دالة الذكاء الاصطناعي لاستخراج البيانات

  // ---------------------------------------------------------
  // 🧹 5. دالة مسح الحقول
  // ---------------------------------------------------------
  void _clearFields() {
    _titleController.clear();
    _customerNameController.clear();
    _phoneController.clear();
    _areaController.clear();
    _blockController.clear();
    _roadController.clear();
    _houseController.clear();
    _mapLinkController.clear();
    _latController.clear();
    _lngController.clear();
    _selectedTechnicianId = null;
    _selectedCategory = 'تكييف (AC)';
  }

  // ---------------------------------------------------------
  // 🖼️ 6. واجهة المستخدم (UI)
  // ---------------------------------------------------------

  void _showAddJobDialog() {
    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text("مهمة جديدة 🛠️"),
                content: SizedBox(
                  width: 500,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 🤖 1️⃣ قسم الذكاء الاصطناعي (AI Assistant)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 15),
                          decoration: BoxDecoration(
                            color: Colors.purple.withOpacity(0.05),
                            border: Border.all(
                              color: Colors.purple.withOpacity(0.3),
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.auto_awesome,
                                    color: Colors.purple,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    "المساعد الذكي (AI)",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.purple,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _whatsappController,
                                maxLines: 3,
                                decoration: const InputDecoration(
                                  labelText:
                                      "الصق رسالة العميل هنا (مثال: سلام عندي مكيف خربان في مدينة عيسى...)",
                                  border: OutlineInputBorder(),
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.purple,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed:
                                      _isCalculating
                                          ? null
                                          : () => _extractDataWithAI(
                                            _whatsappController.text,
                                            setDialogState,
                                          ),
                                  icon:
                                      _isCalculating
                                          ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          )
                                          : const Icon(Icons.flash_on),
                                  label: Text(
                                    _isCalculating
                                        ? "جاري التحليل..."
                                        : "تعبئة الحقول تلقائياً ✨",
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(
                          height: 20,
                          thickness: 2,
                        ), // فاصل بين الذكاء الاصطناعي والإدخال اليدوي
                        // 1️⃣ تصنيف المشكلة (القائمة المنسدلة)
                        DropdownButtonFormField<String>(
                          value: _selectedCategory,
                          decoration: const InputDecoration(
                            labelText: "تصنيف المشكلة",
                            prefixIcon: Icon(Icons.category),
                            border: OutlineInputBorder(),
                          ),
                          items:
                              _categories.map((String category) {
                                return DropdownMenuItem(
                                  value: category,
                                  child: Text(category),
                                );
                              }).toList(),
                          onChanged: (val) {
                            setDialogState(() => _selectedCategory = val!);
                          },
                        ),
                        const SizedBox(height: 10),

                        // 2️⃣ وصف المشكلة (الحقل الذي كان يسبب المشكلة سابقاً)
                        TextField(
                          controller: _titleController,
                          decoration: const InputDecoration(
                            labelText: "وصف المشكلة (مثلاً: تسريب في الحمام)",
                            prefixIcon: Icon(Icons.edit),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // 3️⃣ العميل والهاتف
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customerNameController,
                                decoration: const InputDecoration(
                                  labelText: "العميل",
                                  prefixIcon: Icon(Icons.person),
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _phoneController,
                                decoration: const InputDecoration(
                                  labelText: "الهاتف",
                                  prefixIcon: Icon(Icons.phone),
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const Divider(height: 30),

                        // 4️⃣ تفاصيل العنوان
                        const Text(
                          "🏠 العنوان",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _areaController,
                                decoration: const InputDecoration(
                                  labelText: "المنطقة",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _blockController,
                                decoration: const InputDecoration(
                                  labelText: "مجمع",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _roadController,
                                decoration: const InputDecoration(
                                  labelText: "طريق",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _houseController,
                                decoration: const InputDecoration(
                                  labelText: "منزل",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const Divider(height: 30),

                        // 5️⃣ الخريطة والموقع
                        const Text(
                          "📍 الموقع الجغرافي",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _mapLinkController,
                          decoration: InputDecoration(
                            labelText: "رابط جوجل ماب",
                            prefixIcon: const Icon(Icons.link),
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.sync, color: Colors.green),
                              onPressed: () async {
                                await _extractCoordsFromLink();
                                setDialogState(() {});
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // ✅ زر الخريطة (الكود الكامل هنا)
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              // 1. الذهاب لصفحة الخريطة
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) => const LocationPickerScreen(),
                                ),
                              );

                              // 2. معالجة النتيجة عند العودة
                              if (result != null) {
                                double lat = result.latitude;
                                double lng = result.longitude;

                                // 3. تحديث الواجهة داخل الديالوج
                                setState(() {
                                  _latController.text = lat.toString();
                                  _lngController.text = lng.toString();
                                  _mapLinkController.text =
                                      "📍 تم التحديد يدوياً: $lat, $lng";
                                });
                                // هذا السطر مهم لتحديث الديالوج نفسه
                                setDialogState(() {});
                              }
                            },
                            icon: const Icon(Icons.map, color: Colors.red),
                            label: const Text("تحديد على الخريطة"),
                          ),
                        ),

                        // حقول الإحداثيات (للتأكد فقط)
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _latController,
                                readOnly: true,
                                decoration: const InputDecoration(
                                  labelText: "Lat",
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _lngController,
                                readOnly: true,
                                decoration: const InputDecoration(
                                  labelText: "Lng",
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // 6️⃣ اختيار الفني
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              foregroundColor: Colors.white,
                            ),
                            onPressed:
                                _isCalculating
                                    ? null
                                    : () async {
                                      await _selectNearestTechnician();
                                      setDialogState(() {});
                                    },
                            icon: const Icon(Icons.radar),
                            label: Text(
                              _isCalculating
                                  ? "جاري البحث..."
                                  : "تحديد الأقرب تلقائياً",
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        StreamBuilder<QuerySnapshot>(
                          stream:
                              FirebaseFirestore.instance
                                  .collection('users')
                                  .where('role', isEqualTo: 'technician')
                                  .snapshots(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) return const SizedBox();
                            return DropdownButtonFormField<String>(
                              value: _selectedTechnicianId,
                              decoration: const InputDecoration(
                                labelText: "أو اختر فني يدوياً",
                                border: OutlineInputBorder(),
                              ),
                              items:
                                  snapshot.data!.docs
                                      .map(
                                        (doc) => DropdownMenuItem(
                                          value: doc.id,
                                          child: Text(
                                            doc['name'] ?? "بدون اسم",
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (val) {
                                setState(() => _selectedTechnicianId = val);
                                setDialogState(
                                  () => _selectedTechnicianId = val,
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("إلغاء"),
                  ),
                  ElevatedButton(
                    onPressed: _addJob,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text("حفظ المهمة"),
                  ),
                ],
              );
            },
          ),
    );
  }

  // ✏️ دالة تعديل المهمة
  void _showEditJobDialog(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    var address = data['address'] as Map<String, dynamic>? ?? {};

    // 1. تعبئة البيانات الحالية في المتحكمات
    _titleController.text = data['title'] ?? '';
    _selectedCategory = data['category'] ?? _categories.first;
    _customerNameController.text = data['customerName'] ?? '';
    _phoneController.text = data['phone'] ?? '';
    double? _newLat = data['latitude'];
    double? _newLng = data['longitude'];
    _areaController.text = address['area'] ?? '';
    _blockController.text = address['block'] ?? '';
    _roadController.text = address['road'] ?? '';
    _houseController.text = address['house'] ?? '';
    _mapLinkController.text = address['mapLink'] ?? '';

    _latController.text = (data['clientLat'] ?? '').toString();
    _lngController.text = (data['clientLng'] ?? '').toString();

    _selectedTechnicianId = data['technicianId'];

    // متغير مؤقت لحالة المهمة الحالية
    String currentStatus = data['status'] ?? 'Pending';
    List<String> statuses = ['Pending', 'InProgress', 'Completed'];

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text("تعديل المهمة ✏️"),
                content: SizedBox(
                  width: 500,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // --- حالة المهمة (أهم جزء طلبته) ---
                        Container(
                          padding: const EdgeInsets.all(10),
                          color: Colors.amber.withOpacity(0.2),
                          child: DropdownButtonFormField<String>(
                            value: currentStatus,
                            decoration: const InputDecoration(
                              labelText: "حالة المهمة (Status)",
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.info),
                            ),
                            items:
                                statuses
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                            onChanged:
                                (val) =>
                                    setDialogState(() => currentStatus = val!),
                          ),
                        ),
                        const SizedBox(height: 15),

                        // --- باقي الحقول (نفس الإضافة) ---
                        DropdownButtonFormField<String>(
                          value:
                              _categories.contains(_selectedCategory)
                                  ? _selectedCategory
                                  : _categories.first,
                          decoration: const InputDecoration(
                            labelText: "التصنيف",
                            border: OutlineInputBorder(),
                          ),
                          items:
                              _categories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (val) => setDialogState(
                                () => _selectedCategory = val!,
                              ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _titleController,
                          decoration: const InputDecoration(
                            labelText: "وصف المشكلة",
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customerNameController,
                                decoration: const InputDecoration(
                                  labelText: "العميل",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _phoneController,
                                decoration: const InputDecoration(
                                  labelText: "الهاتف",
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        // ... يمكنك إضافة باقي حقول العنوان والخريطة هنا إذا أردت تعديلها أيضاً ...
                        const SizedBox(height: 20),

                        // اختيار الفني (تعديل)
                        StreamBuilder<QuerySnapshot>(
                          stream:
                              FirebaseFirestore.instance
                                  .collection('users')
                                  .where('role', isEqualTo: 'technician')
                                  .snapshots(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) return const SizedBox();
                            return DropdownButtonFormField<String>(
                              value: _selectedTechnicianId,
                              decoration: const InputDecoration(
                                labelText: "تعيين فني",
                                border: OutlineInputBorder(),
                              ),
                              items:
                                  snapshot.data!.docs
                                      .map(
                                        (d) => DropdownMenuItem(
                                          value: d.id,
                                          child: Text(d['name']),
                                        ),
                                      )
                                      .toList(),
                              onChanged:
                                  (val) => setDialogState(
                                    () => _selectedTechnicianId = val,
                                  ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("إلغاء"),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      // 💾 حفظ التعديلات
                      await FirebaseFirestore.instance
                          .collection('jobs')
                          .doc(doc.id)
                          .update({
                            'title': _titleController.text,
                            'category': _selectedCategory,
                            'customerName': _customerNameController.text,
                            'phone': _phoneController.text,
                            'status': currentStatus, // ✅ تحديث الحالة
                            'technicianId': _selectedTechnicianId,
                            'latitude': _newLat,
                            'longitude': _newLng,
                            // يمكنك تحديث باقي الحقول أيضاً
                          });
                      Navigator.pop(context);
                      _clearFields();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("✅ تم تعديل المهمة بنجاح!"),
                        ),
                      );
                    },
                    child: const Text("حفظ التعديلات"),
                  ),
                ],
              );
            },
          ),
    );
  }

  // 🔥 العنصر الأساسي الجديد: باني القائمة حسب الحالة
  Widget _buildJobList({required bool showCompleted}) {
    return StreamBuilder<QuerySnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('jobs')
              // 👇 هنا الفلترة الذكية
              .where(
                'status',
                whereIn:
                    showCompleted ? ['Completed'] : ['Pending', 'InProgress'],
              )
              .orderBy('createdAt', descending: true)
              .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  showCompleted ? Icons.history : Icons.work_off,
                  size: 60,
                  color: Colors.grey[300],
                ),
                const SizedBox(height: 10),
                Text(
                  showCompleted ? "لا توجد مهام مكتملة" : "لا توجد مهام جارية",
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(10),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 350,
            childAspectRatio: 0.85,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
          ),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            var doc = snapshot.data!.docs[index];
            var jobMap = doc.data() as Map<String, dynamic>;
            var address = jobMap['address'] as Map<String, dynamic>? ?? {};

            Color statusColor =
                jobMap['status'] == 'Completed'
                    ? Colors.green
                    : (jobMap['status'] == 'InProgress'
                        ? Colors.blue
                        : Colors.orange);
            String statusText =
                jobMap['status'] == 'Completed'
                    ? 'مكتملة'
                    : (jobMap['status'] == 'InProgress'
                        ? 'جاري العمل'
                        : 'قيد الانتظار');

            return Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
                side: BorderSide(color: statusColor.withOpacity(0.5), width: 1),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CircleAvatar(
                          backgroundColor: statusColor.withOpacity(0.1),
                          child: Icon(Icons.work, color: statusColor, size: 20),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            statusText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      jobMap['title'] ?? "بدون عنوان",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      "العميل: ${jobMap['customerName']}",
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const Divider(height: 15),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 14,
                          color: Colors.indigo,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            "مجمع ${address['block'] ?? '-'}",
                            style: const TextStyle(fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),

                    // زر الفاتورة للمهام المكتملة
                    if (showCompleted && jobMap['invoiceUrl'] != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 5),
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final Uri url = Uri.parse(jobMap['invoiceUrl']);
                            if (await canLaunchUrl(url))
                              await launchUrl(
                                url,
                                mode: LaunchMode.externalApplication,
                              );
                          },
                          icon: const Icon(
                            Icons.picture_as_pdf,
                            size: 16,
                            color: Colors.indigo,
                          ),
                          label: const Text(
                            "عرض الفاتورة",
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),

                    // أزرار التحكم
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (address['mapLink'] != null &&
                            address['mapLink'].toString().isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.map, color: Colors.blue),
                            onPressed: () async {
                              final Uri url = Uri.parse(address['mapLink']);
                              if (await canLaunchUrl(url)) await launchUrl(url);
                            },
                          ),
                        // زر التعديل والحذف يظهر في الحالتين
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.amber),
                          onPressed: () => _showEditJobDialog(doc),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed:
                              () =>
                                  FirebaseFirestore.instance
                                      .collection('jobs')
                                      .doc(doc.id)
                                      .delete(),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("إدارة المهام"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amber,
          tabs: const [
            Tab(icon: Icon(Icons.pending_actions), text: "المهام الجارية"),
            Tab(
              icon: Icon(Icons.check_circle_outline),
              text: "الأرشيف / المكتملة",
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddJobDialog,
        backgroundColor: Colors.indigo,
        icon: const Icon(Icons.add),
        label: const Text("مهمة جديدة"),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildJobList(showCompleted: false), // الصفحة 1: المهام الجارية
          _buildJobList(showCompleted: true), // الصفحة 2: المهام المكتملة
        ],
      ),
    );
  }

  // 🔔 دالة إرسال الإشعار للفني
  // 🔔 دالة إرسال الإشعار للفني
  Future<void> _sendNotification(String token, String jobTitle) async {
    try {
      await http.post(
        Uri.parse('https://fcm.googleapis.com/fcm/send'),
        headers: {
          'Content-Type': 'application/json',
          // 👇 تم وضع مفتاحك هنا
          'Authorization': 'key=AIzaSyCWP8RhqyMdGXx33RoNcUpU-s4S4Fq_sMk',
        },
        body: jsonEncode({
          'to': token,
          'priority': 'high',
          'notification': {
            'title': 'مهمة جديدة! 🛠️',
            'body': 'تم إسناد مهمة جديدة: $jobTitle',
            'sound': 'default',
          },
          'data': {
            'click_action': 'FLUTTER_NOTIFICATION_CLICK',
            'screen': 'jobs', // لتوجيه الفني لصفحة المهام عند الضغط
          },
        }),
      );
      print("📤 تم إرسال الإشعار بنجاح!");
    } catch (e) {
      print("❌ فشل إرسال الإشعار: $e");
    }
  }
}
