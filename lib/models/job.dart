import 'package:cloud_firestore/cloud_firestore.dart';

class Job {
  final String id;
  final String technicianId;
  final String category;
  final String title;
  final String description;
  final String customerName;
  final String phone;
  
  // 📍 توحيد المسميات لتطابق Firebase تماماً
  final double clientLat; 
  final double clientLng;

  final Map<String, dynamic>? address;
  String status;
  String notes;
  String? startTime;
  String? beforeImageUrl;
  String? afterImageUrl;
  String? signatureUrl;
  bool isCompleted;
  final DateTime createdAt;

  Job({
    required this.id,
    required this.technicianId,
    required this.title,
    this.description = '',
    required this.customerName,
    required this.phone,
    required this.clientLat,
    required this.clientLng,
    this.address,
    this.status = "Pending",
    this.notes = "",
    this.startTime,
    this.beforeImageUrl,
    this.afterImageUrl,
    this.signatureUrl,
    this.isCompleted = false,
    required this.createdAt,
    required this.category,
  });

  // 1️⃣ تحويل من Firebase إلى كائن Job
  factory Job.fromMap(Map<String, dynamic> data, String documentId) {
    return Job(
      id: documentId,
      technicianId: data['technicianId'] ?? '',
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      customerName: data['customerName'] ?? '',
      phone: data['phone'] ?? '',
      
      // القراءة من الحقول الصحيحة في Firebase
      clientLat: (data['clientLat'] as num?)?.toDouble() ?? 0.0,
      clientLng: (data['clientLng'] as num?)?.toDouble() ?? 0.0,

      address: data['address'] is Map<String, dynamic> ? data['address'] : null,
      status: data['status'] ?? 'Pending',
      notes: data['notes'] ?? '',
      startTime: data['startTime'],
      beforeImageUrl: data['beforeImageUrl'],
      afterImageUrl: data['afterImageUrl'],
      signatureUrl: data['signatureUrl'],
      isCompleted: data['isCompleted'] ?? false,
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      category: data['category'] ?? 'General',
    );
  }

  // 2️⃣ تحويل من Job إلى Map للحفظ في Firebase
  Map<String, dynamic> toMap() {
    return {
      'technicianId': technicianId,
      'title': title,
      'description': description,
      'customerName': customerName,
      'phone': phone,
      'clientLat': clientLat, // ✅ التأكد من الإرسال بالاسم الصحيح
      'clientLng': clientLng, // ✅ التأكد من الإرسال بالاسم الصحيح
      'address': address,
      'status': status,
      'notes': notes,
      'startTime': startTime,
      'beforeImageUrl': beforeImageUrl,
      'afterImageUrl': afterImageUrl,
      'signatureUrl': signatureUrl,
      'isCompleted': isCompleted,
      'createdAt': Timestamp.fromDate(createdAt),
      'category': category,
    };
  }
}