import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:flutter/foundation.dart'; // 👈 ضروري لعمل الشرط kIsWeb
import '../models/job.dart';
import '../providers/job_provider.dart';
import '../components/service_selection_dialog.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:http/http.dart' as http;
import 'dart:convert';

class JobDetailScreen extends StatefulWidget {
  final Job job;
  const JobDetailScreen({super.key, required this.job});

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  late stt.SpeechToText _speech;
  bool _isListening = false;
  final TextEditingController _notesController = TextEditingController();
  final SignatureController _sigController = SignatureController(
    penStrokeWidth: 3,
    penColor: Colors.black,
  );

  Uint8List? _beforeImageBytes;
  Uint8List? _afterImageBytes;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _notesController.text = widget.job.notes;
    _speech = stt.SpeechToText();
  }

  // 🎤 1. دالة الاستماع للصوت وتحويله لنص
  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) => print('onStatus: $val'),
        onError: (val) => print('onError: $val'),
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'ar_SA', // 👈 لدعم اللغة العربية بامتياز
          onResult:
              (val) => setState(() {
                _notesController.text = val.recognizedWords;
              }),
        );
      } else {
        _showError("⚠️ الميكروفون غير متاح أو لا توجد صلاحية");
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  // 🪄 2. دالة تحويل الكلام العامي لتقرير احترافي
  Future<void> _formalizeNotesWithAI() async {
    String rawText = _notesController.text;
    if (rawText.trim().isEmpty) {
      _showError("⚠️ يرجى التحدث أو كتابة ملاحظة أولاً");
      return;
    }

    setState(() => _isProcessing = true);

    // 🔑 ضع مفتاحك الخاص بـ Gemini هنا
    const String apiKey = "AIzaSyCd68NjbzjCewoUkHDu6Xj--kjQT4KPzjI";

    try {
      // الرابط الجديد المستقر
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
      );

      // هنا نعطي الأمر للذكاء الاصطناعي (الـ Prompt)
      final prompt = '''
      أنت مهندس صيانة محترف. 
      اقرأ ملاحظة الفني المكتوبة بالعامية، وقم بإعادة صياغتها إلى "لغة عربية فصحى رسمية، احترافية، وموجزة" لتوضع في تقرير فاتورة للعميل.
      اكتب النص المصاغ فقط بدون أي مقدمات أو إضافات.
      الملاحظة: "$rawText"
      ''';

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({
          "contents": [
            {
              "parts": [
                {"text": prompt},
              ],
            },
          ],
        }),
      );

      if (!mounted) return; // 🛑 حماية من الانهيار

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        String responseText =
            responseData['candidates'][0]['content']['parts'][0]['text'];

        setState(() {
          _notesController.text = responseText.trim();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✨ تم صياغة التقرير باحترافية!"),
            backgroundColor: Colors.purple,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      _showError("حدث خطأ في الذكاء الاصطناعي");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // 🖨️ دالة طباعة الفاتورة
  // 🖨️ دالة طباعة الفاتورة (مع دعم اللغة العربية)
  Future<void> _generatePdfInvoice(
    double total,
    List<Map<String, dynamic>> services, {
    bool isShare = false,
  }) async {
    final pdf = pw.Document();

    // 1. تحميل الخط العربي
    final font = await PdfGoogleFonts.cairoRegular();
    final fontBold = await PdfGoogleFonts.cairoBold();

    // 2. تصميم الفاتورة
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: fontBold),
        textDirection: pw.TextDirection.rtl, // 👈 مهم جداً للعربية
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // الرأس
              pw.Header(
                level: 0,
                child: pw.Center(
                  child: pw.Text(
                    "فاتورة خدمة - Smart Fix",
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(height: 20),

              // معلومات العميل
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("العميل: ${widget.job.customerName}"),
                  pw.Text(
                    "التاريخ: ${DateTime.now().toString().split(' ')[0]}",
                  ),
                ],
              ),
              pw.Divider(),

              // جدول الخدمات
              pw.Table.fromTextArray(
                border: pw.TableBorder.all(),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey300,
                ),
                headers: ['الخدمة', 'السعر'],
                data:
                    services
                        .map((s) => [s['name'], "${s['price']} BD"])
                        .toList(),
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                cellAlignment: pw.Alignment.centerRight,
              ),

              pw.Divider(),

              // الإجمالي
              pw.Align(
                alignment: pw.Alignment.centerLeft,
                child: pw.Text(
                  "الإجمالي: $total BD",
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.indigo,
                  ),
                ),
              ),

              pw.Spacer(),
              pw.Center(child: pw.Text("شكراً لثقتكم بنا!")),
            ],
          );
        },
      ),
    );

    // 3. الاختيار: إما مشاركة (واتساب) أو طباعة/تحميل
    if (isShare) {
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'invoice_${widget.job.id}.pdf',
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );
    }
  }

  // ----------------------------------------------------------------
  // 📞 1. دوال التواصل (اتصال، واتساب، خريطة)
  // ----------------------------------------------------------------

  Future<void> _makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(launchUri)) {
      await launchUrl(launchUri);
    } else {
      _showError("تعذر إجراء الاتصال");
    }
  }

  Future<void> _openWhatsApp(String phoneNumber) async {
    // تنظيف الرقم من المسافات أو الرموز
    String cleanNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');
    // إضافة كود الدولة إذا لم يكن موجوداً (مثلاً البحرين 973)
    if (!cleanNumber.startsWith('973') && cleanNumber.length == 8) {
      cleanNumber = '973$cleanNumber';
    }

    final Uri whatsappUri = Uri.parse("https://wa.me/$cleanNumber");
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else {
      _showError("تعذر فتح واتساب");
    }
  }

  Future<void> _openMap(double lat, double lng) async {
    if (lat == 0 || lng == 0) {
      _showError("🚫 لا يوجد موقع مسجل لهذا العميل");
      return;
    }
    // رابط جوجل ماب المباشر
    final Uri googleMapsUri = Uri.parse("google.navigation:q=$lat,$lng&mode=d");

    // محاولة فتح التطبيق، وإذا فشل نفتح المتصفح
    try {
      if (await canLaunchUrl(googleMapsUri)) {
        await launchUrl(googleMapsUri);
      } else {
        // البديل: فتح في المتصفح
        final Uri browserUri = Uri.parse(
          "https://www.google.com/maps/search/?api=1&query=$lat,$lng",
        );
        await launchUrl(browserUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      _showError("تعذر فتح الخريطة");
    }
  }

  // ----------------------------------------------------------------
  // 📸 التقاط الصور
  // ----------------------------------------------------------------
  Future<void> _pickImage(bool isBefore) async {
    final picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 30,
      maxWidth: 800,
    );

    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      setState(() {
        if (isBefore)
          _beforeImageBytes = bytes;
        else
          _afterImageBytes = bytes;
      });
    }
  }

  // 🏁 دالة إتمام المهمة المعدلة (معالجة الأخطاء + الفاتورة + واتساب)
  Future<void> _processJobCompletion(
    List<dynamic> rawServices,
    JobProvider provider,
  ) async {
    setState(() => _isProcessing = true);

    try {
      int totalStandardMinutes = 0;
      List<Map<String, dynamic>> finalServicesList = [];
      double totalMoney = 0;

      // 1. استخراج البيانات بأمان تام لتجنب خطأ 'minutes'
      for (var item in rawServices) {
        // نستخدم try-catch داخلي لضمان عدم توقف الحلقة إذا غاب حقل minutes
        int minutesValue = 0;
        try {
          minutesValue = (item as dynamic).minutes ?? 60;
        } catch (e) {
          minutesValue = 60; // قيمة افتراضية في حال الخطأ
        }

        double priceValue = ((item as dynamic).price as num).toDouble();
        String name = (item as dynamic).name;

        totalMoney += priceValue;
        totalStandardMinutes += minutesValue;

        finalServicesList.add({
          'name': name,
          'price': priceValue,
          'minutes': minutesValue,
        });
      }

      // 2. حساب الوقت الفعلي
      int actualDurationMinutes = 1;
      DocumentSnapshot doc =
          await FirebaseFirestore.instance
              .collection('jobs')
              .doc(widget.job.id)
              .get();

      if (doc.exists && doc.data() != null) {
        var data = doc.data() as Map<String, dynamic>;
        if (data['startedAt'] != null) {
          Timestamp startTime = data['startedAt'];
          actualDurationMinutes =
              DateTime.now().difference(startTime.toDate()).inMinutes;
          if (actualDurationMinutes <= 0) actualDurationMinutes = 1;
        }
      }

      // 3. حساب النجوم ⭐
      int stars = 5;
      if (actualDurationMinutes > totalStandardMinutes) stars = 4;
      if (actualDurationMinutes > totalStandardMinutes * 1.5) stars = 3;

      // 4. رفع الصور (تم اختصارها للسرعة، تأكد من وجود دوال الرفع لديك)
      String? beforeUrl = await _uploadFile(
        _beforeImageBytes,
        "before_${widget.job.id}",
      );
      String? afterUrl = await _uploadFile(
        _afterImageBytes,
        "after_${widget.job.id}",
      );
      String? sigUrl = await _uploadFile(
        await _sigController.toPngBytes(),
        "sig_${widget.job.id}",
      );

      // 5. التحديث الحاسم في الفايربيس (تغيير الحالة لـ Completed)
      await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.job.id)
          .update({
            'status':
                'Completed', // ✅ سيؤدي هذا لاختفاء المهمة من القائمة النشطة
            'completedAt': FieldValue.serverTimestamp(),
            'durationMinutes': actualDurationMinutes,
            'rating': stars,
            'services': finalServicesList,
            'totalPrice': totalMoney,
            'technicianNotes': _notesController.text.trim(),
            'beforeImage': beforeUrl,
            'afterImage': afterUrl,
            'signature': sigUrl,
          });

      // 6. تحديث تقييم الفني (Transaction)
      await _updateTechnicianRating(stars);

      setState(() => _isProcessing = false);

      // 7. إظهار نافذة النجاح (الفاتورة + واتساب) 🚀
      if (mounted) {
        _showSuccessDialog(totalMoney, widget.job.phone, finalServicesList);
      }
    } catch (e) {
      setState(() => _isProcessing = false);
      _showError("حدث خطأ أثناء الحفظ: $e");
    }
  }

  // نافذة النجاح مع ميزة الواتساب والفاتورة
  void _showSuccessDialog(
    double total,
    String phone,
    List<Map<String, dynamic>> services,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: const Text(
              "تم الإنجاز بنجاح! 🎉",
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "المبلغ الإجمالي: $total د.ب",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 20),

                // زر التحميل/الطباعة
                ElevatedButton.icon(
                  icon: const Icon(Icons.print),
                  label: const Text("طباعة / تحميل PDF"),
                  onPressed: () {
                    _generatePdfInvoice(total, services, isShare: false);
                  },
                ),
                const SizedBox(height: 10),

                // زر المشاركة عبر واتساب (الحل لمشكلتك)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                  icon: const Icon(Icons.share, color: Colors.white),
                  label: const Text(
                    "إرسال الفاتورة (واتساب)",
                    style: TextStyle(color: Colors.white),
                  ),
                  onPressed: () {
                    // عند الضغط هنا، سيقوم بإنشاء الفاتورة وفتح قائمة المشاركة
                    // الفني يختار "WhatsApp" وسيتم إرسال الملف فوراً
                    _generatePdfInvoice(total, services, isShare: true);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: const Text("العودة للقائمة"),
              ),
            ],
          ),
    );
  }

  // دالة تحديث التقييم (منفصلة للتنظيم)
  Future<void> _updateTechnicianRating(int stars) async {
    DocumentReference techRef = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.job.technicianId);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      DocumentSnapshot techSnapshot = await transaction.get(techRef);
      if (techSnapshot.exists) {
        var techData = techSnapshot.data() as Map<String, dynamic>;
        double currentTotal = (techData['totalRatingScore'] ?? 0).toDouble();
        int currentCount = (techData['ratingCount'] ?? 0).toInt();
        double newTotal = currentTotal + stars;
        int newCount = currentCount + 1;
        transaction.update(techRef, {
          'totalRatingScore': newTotal,
          'ratingCount': newCount,
          'averageRating': double.parse(
            (newTotal / newCount).toStringAsFixed(1),
          ),
        });
      }
    });
  }

  Future<String?> _uploadFile(Uint8List? data, String fileName) async {
    if (data == null) return null;
    try {
      final ref = FirebaseStorage.instance.ref().child(
        'job_evidence/$fileName.jpg',
      );
      await ref.putData(data);
      return await ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  // ----------------------------------------------------------------
  // 📍 دالة البدء (Geofencing)
  // ----------------------------------------------------------------
  Future<void> _handleStartJob(JobProvider provider, Job job) async {
    setState(() => _isProcessing = true);
    try {
      if (job.clientLat == 0 || job.clientLng == 0) {
        _showError("⚠️ لا يوجد موقع مسجل للعميل!");
        setState(() => _isProcessing = false);
        return;
      }

      // 🧠 الحل الذكي:
      // إذا كنا على الويب (لابتوب) نستخدم دقة متوسطة لتجنب التعليق
      // وإذا كنا على الموبايل نستخدم دقة عالية
      LocationAccuracy accuracy =
          kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high;

      Position technicianLocation = await Geolocator.getCurrentPosition(
        desiredAccuracy: accuracy,
        timeLimit: const Duration(seconds: 10), // مهلة 10 ثواني كحد أقصى
      );

      double distanceInMeters = Geolocator.distanceBetween(
        technicianLocation.latitude,
        technicianLocation.longitude,
        job.clientLat,
        job.clientLng,
      );

      // على الموبايل نجعل المسافة المسموحة 500 متر (أدق)
      // على الويب نجعلها 2000 متر (للتسهيل)
      double allowedRadius = kIsWeb ? 2000.0 : 500.0;

      print("📍 المسافة: ${distanceInMeters.toInt()} متر | الدقة: $accuracy");

      if (distanceInMeters > allowedRadius) {
        _showError(
          "🚫 أنت بعيد جداً! المسافة: ${distanceInMeters.toInt()} متر.",
        );
        setState(() => _isProcessing = false);
        return;
      }

      await FirebaseFirestore.instance.collection('jobs').doc(job.id).update({
        'status': 'InProgress',
        'startedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print("Error: $e");
      _showError("تعذر تحديد الموقع. تأكد من تفعيل GPS.");
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  // ----------------------------------------------------------------
  // 🖥️ واجهة المستخدم (UI)
  // ----------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('jobs')
              .doc(widget.job.id)
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Scaffold(body: Center(child: Text("المهمة غير موجودة")));
        }

        var jobData = snapshot.data!.data() as Map<String, dynamic>;
        Job currentJob = Job.fromMap(jobData, widget.job.id);

        return Scaffold(
          appBar: AppBar(
            title: const Text("تفاصيل المهمة"),
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
          ),
          body:
              _isProcessing
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                    child: Column(
                      children: [
                        // 1️⃣ بطاقة العميل وأزرار التواصل (الجزء الجديد) ✨
                        _buildCustomerInfoCard(currentJob),

                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              // 2️⃣ حالة المهمة
                              _buildStatusBanner(currentJob.status),
                              const SizedBox(height: 20),

                              // 3️⃣ زر البدء
                              if (currentJob.status == 'Pending')
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      50,
                                    ),
                                    backgroundColor: Colors.indigo,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.play_arrow,
                                    color: Colors.white,
                                  ),
                                  label: const Text(
                                    "تحقق من الموقع وابدأ العمل",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                    ),
                                  ),
                                  onPressed:
                                      () => _handleStartJob(
                                        context.read<JobProvider>(),
                                        currentJob,
                                      ),
                                ),

                              // 4️⃣ أدوات العمل (صور، ملاحظات، توقيع)
                              if (currentJob.status == 'InProgress') ...[
                                _buildInProgressTools(currentJob),
                              ],

                              // 5️⃣ رسالة الانتهاء
                              if (currentJob.status == 'Completed')
                                const Column(
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      color: Colors.green,
                                      size: 80,
                                    ),
                                    Text(
                                      "✅ المهمة مكتملة",
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
        );
      },
    );
  }

  // --- Widgets مساعدة للتصميم ---

  Widget _buildCustomerInfoCard(Job job) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 30,
            backgroundColor: Colors.indigoAccent,
            child: Icon(Icons.person, size: 35, color: Colors.white),
          ),
          const SizedBox(height: 10),
          Text(
            job.customerName,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(
            job.phone,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
          const SizedBox(height: 5),
          // عرض العنوان بشكل مبسط
          if (job.address != null)
            Text(
              "منزل ${job.address!['house'] ?? '-'}، طريق ${job.address!['road'] ?? '-'}، مجمع ${job.address!['block'] ?? '-'}",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.indigo),
            ),

          const SizedBox(height: 20),

          // 🔥 أزرار التواصل الثلاثة
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildCircleBtn(
                Icons.call,
                Colors.green,
                () => _makePhoneCall(job.phone),
              ),
              const SizedBox(width: 20),
              _buildCircleBtn(
                Icons.message,
                Colors.teal,
                () => _openWhatsApp(job.phone),
              ), // واتساب
              const SizedBox(width: 20),
              _buildCircleBtn(
                Icons.map,
                Colors.blue,
                () => _openMap(job.clientLat, job.clientLng),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCircleBtn(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          shape: BoxShape.circle,
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Icon(icon, color: color, size: 28),
      ),
    );
  }

  Widget _buildStatusBanner(String status) {
    Color color =
        status == 'InProgress'
            ? Colors.blue
            : (status == 'Completed' ? Colors.green : Colors.orange);
    String text =
        status == 'InProgress'
            ? "جار العمل ⏱️"
            : (status == 'Completed' ? "مكتملة ✅" : "قيد الانتظار ⏳");

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildInProgressTools(Job currentJob) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "📸 توثيق العمل",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildPhotoBtn(
              "قبل العمل",
              _beforeImageBytes,
              () => _pickImage(true),
            ),
            const SizedBox(width: 10),
            _buildPhotoBtn(
              "بعد العمل",
              _afterImageBytes,
              () => _pickImage(false),
            ),
          ],
        ),
        const SizedBox(height: 20),

        const Text(
          "📝 ملاحظات الفني",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. حقل النص مع زر الميكروفون
            Expanded(
              child: TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: "تحدث أو اكتب ما تم إنجازه...",
                  suffixIcon: IconButton(
                    icon: Icon(
                      _isListening ? Icons.mic : Icons.mic_none,
                      color: _isListening ? Colors.red : Colors.grey,
                      size: 28,
                    ),
                    onPressed: _listen,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // 2. الزر السحري للذكاء الاصطناعي 🪄
            Column(
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(12),
                  ),
                  onPressed: _isProcessing ? null : _formalizeNotesWithAI,
                  child: const Icon(Icons.auto_awesome, color: Colors.white),
                ),
                const SizedBox(height: 5),
                const Text(
                  "تنسيق بـ AI",
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.purple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),

        const Text(
          "✍️ توقيع العميل",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Container(
          decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
          child: Signature(
            controller: _sigController,
            height: 120,
            backgroundColor: Colors.grey[200]!,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _sigController.clear(),
            child: const Text(
              "مسح التوقيع",
              style: TextStyle(color: Colors.red),
            ),
          ),
        ),
        const SizedBox(height: 20),

        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 55),
            backgroundColor: Colors.green,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () {
            if (_afterImageBytes == null) {
              _showError("⚠️ يجب التقاط صورة بعد العمل");
              return;
            }
            if (_sigController.isEmpty) {
              _showError("⚠️ مطلوب توقيع العميل");
              return;
            }
            showDialog(
              context: context,
              builder:
                  (context) => ServiceSelectionDialog(
                    category: currentJob.category,
                    onConfirmed: (selectedServices) {
                      _processJobCompletion(
                        selectedServices,
                        context.read<JobProvider>(),
                      );
                    },
                  ),
            );
          },
          child: const Text(
            "إتمام المهمة وإصدار الفاتورة ✅",
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoBtn(String label, Uint8List? bytes, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 100,
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade400),
            image:
                bytes != null
                    ? DecorationImage(
                      image: MemoryImage(bytes),
                      fit: BoxFit.cover,
                    )
                    : null,
          ),
          child:
              bytes == null
                  ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.camera_alt, color: Colors.grey),
                      Text(label, style: const TextStyle(color: Colors.grey)),
                    ],
                  )
                  : null,
        ),
      ),
    );
  }
}
