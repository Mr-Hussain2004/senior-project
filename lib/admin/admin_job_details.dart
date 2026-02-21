import 'package:flutter/material.dart';
import '../models/job.dart';

class AdminJobDetailsScreen extends StatelessWidget {
  final Job job;

  const AdminJobDetailsScreen({super.key, required this.job});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("تفاصيل الإنجاز 📋"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. بطاقة المعلومات الأساسية
            _buildInfoCard(),

            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 10),

            // 2. قسم الصور (قبل وبعد)
            const Text(
              "📸 الصور المرفقة:",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                _buildImagePreview(context, "قبل العمل", job.beforeImageUrl),
                const SizedBox(width: 15),
                _buildImagePreview(context, "بعد العمل", job.afterImageUrl),
              ],
            ),

            const SizedBox(height: 25),

            // 3. قسم التوقيع
            const Text(
              "✍️ توقيع العميل:",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              height: 120,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(10),
              ),
              child:
                  job.signatureUrl != null
                      ? Image.network(job.signatureUrl!, fit: BoxFit.contain)
                      : const Center(
                        child: Text(
                          "لا يوجد توقيع",
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
            ),

            const SizedBox(height: 25),

            // 4. ملاحظات الفني
            const Text(
              "📝 ملاحظات الفني:",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.amber[50],
                border: Border.all(color: Colors.amber),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                job.description.isNotEmpty
                    ? job.description
                    : "لا توجد ملاحظات إضافية.", // أو job.notes إذا كان لديك حقل منفصل
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ودجت لعرض المعلومات الأساسية
  Widget _buildInfoCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  job.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                _buildStatusChip(job.status),
              ],
            ),
            const Divider(),
            _buildRow(Icons.person, "العميل:", job.customerName),
            const SizedBox(height: 8),
            _buildRow(Icons.phone, "الهاتف:", job.phone),
            const SizedBox(height: 8),
            _buildRow(
              Icons.calendar_today,
              "التاريخ:",
              job.createdAt.toString().split(' ')[0],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 8),
        Text("$label ", style: const TextStyle(fontWeight: FontWeight.bold)),
        Expanded(child: Text(value, overflow: TextOverflow.ellipsis)),
      ],
    );
  }

  // ودجت لعرض الصورة مع إمكانية التكبير
  Widget _buildImagePreview(
    BuildContext context,
    String label,
    String? imageUrl,
  ) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          GestureDetector(
            onTap: () {
              if (imageUrl != null) _showFullImage(context, imageUrl);
            },
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
                color: Colors.grey[100],
              ),
              child:
                  imageUrl != null
                      ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                        ),
                      )
                      : const Center(
                        child: Icon(
                          Icons.image_not_supported,
                          color: Colors.grey,
                        ),
                      ),
            ),
          ),
        ],
      ),
    );
  }

  // دالة لعرض الصورة بحجم كامل (Zoom)
  void _showFullImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder:
          (_) => Dialog(
            child: InteractiveViewer(
              // يسمح بالتكبير والتصغير
              child: Image.network(imageUrl),
            ),
          ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color = status == 'Completed' ? Colors.green : Colors.orange;
    String text = status == 'Completed' ? "مكتملة" : "قيد العمل";
    return Chip(
      label: Text(text, style: const TextStyle(color: Colors.white)),
      backgroundColor: color,
    );
  }
}
