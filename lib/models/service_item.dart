class ServiceItem {
  final String name;
  final double price;
  final int minutes; // 👈 هذا هو المتغير المفقود الذي يسبب المشكلة
  bool isSelected;

  ServiceItem({
    required this.name,
    required this.price,
    this.minutes = 60, // 👈 قيمة افتراضية (ساعة) لتجنب الأخطاء
    this.isSelected = false,
  });
}
