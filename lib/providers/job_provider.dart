// 👇 تأكد من عدم وجود import 'dart:io'; هنا
import 'dart:typed_data'; // ✅ هذا هو البديل الصحيح
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geolocator/geolocator.dart';
import '../models/job.dart';

class JobProvider with ChangeNotifier {
  List<Job> _jobs = [];
  bool _isLoading = false;

  List<Job> get jobs => _jobs;
  bool get isLoading => _isLoading;

  Future<void> fetchJobs(String technicianId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('jobs')
              .where('technicianId', isEqualTo: technicianId)
              .get();
      _jobs =
          snapshot.docs.map((doc) => Job.fromMap(doc.data(), doc.id)).toList();
    } catch (e) {
      print("Error: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ✅ دالة الموقع (آمنة للويب)
  Future<bool> checkLocation(double siteLat, double siteLng) async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return false;
      }
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      double distanceInMeters = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        siteLat,
        siteLng,
      );
      return distanceInMeters <= 500500; // مسافة كبيرة للتجربة
    } catch (e) {
      return true; // تجاوز الخطأ في الويب للتجربة
    }
  }

  // ✅ دالة الرفع (تستخدم Bytes فقط)
  Future<String> uploadImage(Uint8List imageBytes, String folderName) async {
    try {
      String fileName = DateTime.now().millisecondsSinceEpoch.toString();
      Reference ref = FirebaseStorage.instance.ref().child(
        '$folderName/$fileName.jpg',
      );

      // نستخدم putData لأنها تعمل على الويب والموبايل
      UploadTask uploadTask = ref.putData(
        imageBytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      TaskSnapshot snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      print("Error uploading: $e");
      rethrow;
    }
  }

  Future<void> updateJobFullData({
    required String jobId,
    required String status,
    String? beforeImageUrl,
    String? afterImageUrl,
    String? signatureUrl,
    String? invoiceUrl,
    double? totalPrice,
  }) async {
    Map<String, dynamic> data = {'status': status};

    if (status == 'InProgress') {
      data['startedAt'] = FieldValue.serverTimestamp();
    } else if (status == 'Completed') {
      data['completedAt'] = FieldValue.serverTimestamp();
      data['isCompleted'] = true;
    }

    if (beforeImageUrl != null) data['beforeImageUrl'] = beforeImageUrl;
    if (afterImageUrl != null) data['afterImageUrl'] = afterImageUrl;
    if (signatureUrl != null) data['signatureUrl'] = signatureUrl;
    if (invoiceUrl != null) data['invoiceUrl'] = invoiceUrl;
    if (totalPrice != null)
      data['totalPrice'] = totalPrice; // 💰 2. حفظناه في الداتابيس
    await FirebaseFirestore.instance.collection('jobs').doc(jobId).update(data);

    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index != -1) {
      _jobs[index].status = status;
      if (status == 'Completed') _jobs[index].isCompleted = true;
      notifyListeners();
    }
  }

  Future<void> saveJobNotes(String jobId, String notes) async {
    await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
      'notes': notes,
    });
    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index != -1) {
      _jobs[index].notes = notes;
      notifyListeners();
    }
  }
}
