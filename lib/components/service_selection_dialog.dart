import 'package:flutter/material.dart';
import '../data/services_data.dart'; // ✅ استدعاء ملف البيانات الجديد
import '../models/service_item.dart';

class ServiceSelectionDialog extends StatefulWidget {
  final String category; // ✅ نستقبل التصنيف هنا
  final Function(List<ServiceItem>) onConfirmed;

  const ServiceSelectionDialog({
    super.key,
    required this.category, // مطلوب
    required this.onConfirmed,
  });

  @override
  State<ServiceSelectionDialog> createState() => _ServiceSelectionDialogState();
}

class _ServiceSelectionDialogState extends State<ServiceSelectionDialog> {
  late List<ServiceItem> services;

  @override
  void initState() {
    super.initState();
    // ✅ جلب الخدمات بناءً على التصنيف القادم من المهمة
    // نستخدم map و toList لإنشاء نسخة جديدة لكي لا نعدل القائمة الأصلية
    services =
        ServicesData.getServicesByCategory(widget.category)
            .map((item) => ServiceItem(name: item.name, price: item.price))
            .toList();
  }

  @override
  Widget build(BuildContext context) {
    double total = services
        .where((s) => s.isSelected)
        .fold(0, (sum, item) => sum + item.price);

    return AlertDialog(
      // نعرض اسم القسم للفني ليتأكد
      title: Text(
        "🛠️ خدمات: ${widget.category}",
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: services.length,
                itemBuilder: (context, index) {
                  final item = services[index];
                  return CheckboxListTile(
                    activeColor: Colors.indigo,
                    title: Text(item.name),
                    subtitle: Text(
                      "${item.price} BD",
                      style: const TextStyle(color: Colors.green),
                    ),
                    value: item.isSelected,
                    onChanged: (val) {
                      setState(() => item.isSelected = val ?? false);
                    },
                  );
                },
              ),
            ),
            const Divider(),
            Text(
              "المجموع: ${total.toStringAsFixed(2)} BD",
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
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
          onPressed:
              total == 0
                  ? null
                  : () {
                    widget.onConfirmed(services);
                    Navigator.pop(context);
                  },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
          ),
          child: const Text("إصدار الفاتورة"),
        ),
      ],
    );
  }
}
