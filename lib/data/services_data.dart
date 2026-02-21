import '../models/service_item.dart'; // 👈 استدعاء المودل مباشرة

class ServicesData {
  static final Map<String, List<ServiceItem>> allServices = {
    'تكييف (AC)': [
      ServiceItem(
        name: "غسيل مكيف (Cleaning)",
        price: 5.0,
        minutes: 45,
      ), // ⏱️ 45 دقيقة
      ServiceItem(name: "تعبئة غاز (Gas Refill)", price: 15.0, minutes: 30),
      ServiceItem(name: "تغيير كبستور (Capacitor)", price: 6.0, minutes: 20),
      ServiceItem(
        name: "تغيير كمبريسور (Compressor)",
        price: 80.0,
        minutes: 120,
      ), // ساعتين
      ServiceItem(name: "إصلاح تسريب ماء (Leak Fix)", price: 8.0, minutes: 60),
    ],
    'كهرباء (Electrical)': [
      ServiceItem(name: "تغيير مفتاح (Switch)", price: 3.0, minutes: 15),
      ServiceItem(name: "تغيير مقبس (Socket)", price: 4.0, minutes: 20),
      ServiceItem(name: "فحص شورت (Short Circuit)", price: 10.0, minutes: 60),
      ServiceItem(name: "تمديد أسلاك (Wiring)", price: 12.0, minutes: 90),
      ServiceItem(name: "تغيير قاطع (Breaker)", price: 15.0, minutes: 30),
    ],
    'سباكة (Plumbing)': [
      ServiceItem(name: "تسليك مجاري (Unclogging)", price: 10.0, minutes: 45),
      ServiceItem(name: "تغيير حنفية (Faucet)", price: 5.0, minutes: 20),
      ServiceItem(
        name: "إصلاح تسريب بايب (Pipe Leak)",
        price: 15.0,
        minutes: 60,
      ),
      ServiceItem(name: "تركيب مضخة (Pump)", price: 20.0, minutes: 90),
    ],
    'عام (General)': [
      ServiceItem(name: "فحص عام (Inspection)", price: 5.0, minutes: 30),
      ServiceItem(name: "خدمة طارئة (Emergency)", price: 10.0, minutes: 60),
    ],
  };

  static List<ServiceItem> getServicesByCategory(String category) {
    return allServices[category] ?? allServices['عام (General)']!;
  }
}
