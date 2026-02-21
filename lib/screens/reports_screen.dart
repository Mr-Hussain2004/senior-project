import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart'; // لتنسيق التاريخ
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// ✅ 1. أضفنا هذه المكتبات لعمل الـ CSV
import 'package:csv/csv.dart';
import 'dart:convert';
import 'dart:html' as html;

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime? _startDate;
  DateTime? _endDate;
  List<QueryDocumentSnapshot> _reportData = [];
  bool _isLoading = false;
  double _totalRevenue = 0.0;

  // 📅 دالة اختيار نطاق التاريخ
  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: Colors.indigo,
            colorScheme: const ColorScheme.light(primary: Colors.indigo),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _generateReport(); // جلب البيانات فوراً عند الاختيار
    }
  }

  // 🔍 دالة جلب البيانات وحساب الإجمالي
  Future<void> _generateReport() async {
    if (_startDate == null || _endDate == null) return;

    setState(() => _isLoading = true);

    try {
      // تعديل تاريخ النهاية ليشمل اليوم كاملاً
      DateTime endOfDay = DateTime(
        _endDate!.year,
        _endDate!.month,
        _endDate!.day,
        23,
        59,
        59,
      );

      QuerySnapshot snapshot =
          await FirebaseFirestore.instance
              .collection('jobs')
              .where(
                'createdAt',
                isGreaterThanOrEqualTo: Timestamp.fromDate(_startDate!),
              )
              .where(
                'createdAt',
                isLessThanOrEqualTo: Timestamp.fromDate(endOfDay),
              )
              .get();

      // تصفية المهام المكتملة فقط
      var completedJobs =
          snapshot.docs.where((doc) => doc['status'] == 'Completed').toList();

      // حساب مجموع الأموال الحقيقي
      double calculatedRevenue = 0.0;
      for (var doc in completedJobs) {
        var data = doc.data() as Map<String, dynamic>;
        calculatedRevenue += (data['totalPrice'] ?? 0.0);
      }

      setState(() {
        _reportData = completedJobs;
        _totalRevenue = calculatedRevenue;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("خطأ: $e")));
    }
  }

  // 🖨️ دالة تصدير التقرير PDF
  Future<void> _exportToPDF() async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.cairoRegular();
    final fontBold = await PdfGoogleFonts.cairoBold();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: fontBold),
        textDirection: pw.TextDirection.rtl,
        build: (pw.Context context) {
          return pw.Column(
            children: [
              pw.Header(
                level: 0,
                child: pw.Center(
                  child: pw.Text(
                    "التقرير المالي والإداري",
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                "الفترة من: ${DateFormat('yyyy-MM-dd').format(_startDate!)} إلى: ${DateFormat('yyyy-MM-dd').format(_endDate!)}",
              ),
              pw.Text(
                "تاريخ الإصدار: ${DateFormat('yyyy-MM-dd').format(DateTime.now())}",
              ),
              pw.SizedBox(height: 20),

              // ملخص
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(),
                  color: PdfColors.grey100,
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                  children: [
                    pw.Column(
                      children: [
                        pw.Text("عدد المهام المنجزة"),
                        pw.Text(
                          "${_reportData.length}",
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Text("إجمالي الدخل"),
                        pw.Text(
                          "${_totalRevenue.toStringAsFixed(2)} BD",
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 18,
                            color: PdfColors.green800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // الجدول
              pw.Table.fromTextArray(
                headers: ['عنوان المهمة', 'العميل', 'التاريخ', 'المبلغ (BD)'],
                data:
                    _reportData.map((doc) {
                      var data = doc.data() as Map<String, dynamic>;
                      return [
                        data['title'] ?? '-',
                        data['customerName'] ?? '-',
                        (data['createdAt'] as Timestamp)
                            .toDate()
                            .toString()
                            .split(' ')[0],
                        (data['totalPrice'] ?? 0).toString(),
                      ];
                    }).toList(),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.indigo,
                ),
                cellAlignment: pw.Alignment.centerRight,
                headerAlignment: pw.Alignment.centerRight,
              ),
              pw.Spacer(),
              pw.Divider(),
              pw.Center(
                child: pw.Text("تم إصدار هذا التقرير من نظام Smart Fix"),
              ),
            ],
          );
        },
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'financial_report.pdf',
    );
  }

  // ✅ 2. دالة تصدير CSV (الجديدة)
  void _exportToCSV() {
    List<List<dynamic>> rows = [];

    // عناوين الأعمدة
    rows.add(["عنوان المهمة", "العميل", "الحالة", "التاريخ", "المبلغ (BD)"]);

    // البيانات
    for (var doc in _reportData) {
      var data = doc.data() as Map<String, dynamic>;
      rows.add([
        data['title'] ?? '-',
        data['customerName'] ?? '-',
        data['status'] ?? '-',
        (data['createdAt'] as Timestamp).toDate().toString().split(' ')[0],
        data['totalPrice'] ?? 0,
      ]);
    }

    String csv = const ListToCsvConverter().convert(rows);

    // إضافة BOM لدعم العربية في Excel
    final bytes = utf8.encode('\uFEFF$csv');
    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);

    final anchor =
        html.AnchorElement(href: url)
          ..setAttribute("download", "financial_report.csv")
          ..click();

    html.Url.revokeObjectUrl(url);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("✅ تم تحميل ملف Excel بنجاح"),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "📊 التقارير المالية والإدارية",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
            ),
          ),
          const SizedBox(height: 20),

          // 1. شريط التحكم
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 10),
              ],
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: _selectDateRange,
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    _startDate == null
                        ? "اختر الفترة الزمنية"
                        : "${DateFormat('yyyy-MM-dd').format(_startDate!)} -> ${DateFormat('yyyy-MM-dd').format(_endDate!)}",
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                      horizontal: 20,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _reportData.isEmpty ? null : _exportToPDF,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text("تصدير PDF"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                      horizontal: 20,
                    ),
                  ),
                ),
                // ✅ 3. تم تفعيل زر CSV هنا
                ElevatedButton.icon(
                  onPressed:
                      _reportData.isEmpty
                          ? null
                          : _exportToCSV, // استدعاء الدالة الحقيقية
                  icon: const Icon(Icons.table_chart),
                  label: const Text("CSV"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 15,
                      horizontal: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // 2. بطاقات الملخص
          if (_startDate != null)
            Row(
              children: [
                _buildSummaryCard(
                  "المهام المنجزة",
                  "${_reportData.length}",
                  Colors.blue,
                  Icons.check_circle,
                ),
                const SizedBox(width: 20),
                _buildSummaryCard(
                  "إجمالي الدخل",
                  "${_totalRevenue.toStringAsFixed(2)} BD",
                  Colors.green,
                  Icons.monetization_on,
                ),
              ],
            ),

          const SizedBox(height: 20),

          // 3. جدول البيانات
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _reportData.isEmpty
                    ? const Center(
                      child: Text(
                        "لا توجد بيانات في هذه الفترة",
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                    : Card(
                      child: ListView.separated(
                        itemCount: _reportData.length,
                        separatorBuilder: (c, i) => const Divider(),
                        itemBuilder: (context, index) {
                          var data =
                              _reportData[index].data() as Map<String, dynamic>;
                          return ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.indigo.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.work,
                                color: Colors.indigo,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              data['title'] ?? "بدون عنوان",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              "${data['customerName']} • ${(data['createdAt'] as Timestamp).toDate().toString().split(' ')[0]}",
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Chip(
                                  label: const Text(
                                    "Completed",
                                    style: TextStyle(fontSize: 10),
                                  ),
                                  backgroundColor: Colors.green[100],
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                ),
                                Text(
                                  "${data['totalPrice'] ?? 0} BD",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    Color color,
    IconData icon,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(title, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
