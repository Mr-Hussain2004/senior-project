import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart'; // مكتبة الخرائط
import 'package:latlong2/latlong.dart'; // للإحداثيات
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key});

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1️⃣ الخريطة
          FlutterMap(
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: LatLng(
                26.2285,
                50.5860,
              ), // إحداثيات البحرين (غيرها حسب دولتك)
              initialZoom: 11.0,
            ),
            children: [
              // طبقة الخريطة (شكل الشوارع)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.app',
                tileProvider: CancellableNetworkTileProvider(),
              ),

              // طبقة العلامات (Markers) التي تمثل الفنيين
              StreamBuilder<QuerySnapshot>(
                stream:
                    FirebaseFirestore.instance
                        .collection('users')
                        .where(
                          'role',
                          isEqualTo: 'technician',
                        ) // نجلب الفنيين فقط
                        .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox();

                  List<Marker> markers = [];

                  for (var doc in snapshot.data!.docs) {
                    var data = doc.data() as Map<String, dynamic>;

                    // التأكد أن الفني لديه موقع مسجل
                    if (data['lat'] != null && data['lng'] != null) {
                      double lat = data['lat'];
                      double lng = data['lng'];

                      markers.add(
                        Marker(
                          point: LatLng(lat, lng),
                          width: 80,
                          height: 80,
                          child: Column(
                            children: [
                              // اسم الفني فوق الأيقونة
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(5),
                                  boxShadow: [
                                    BoxShadow(
                                      blurRadius: 3,
                                      color: Colors.black26,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  data['name'] ?? "فني",
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              // أيقونة الفني
                              const Icon(
                                Icons.location_on,
                                color: Colors.red,
                                size: 40,
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                  }

                  return MarkerLayer(markers: markers);
                },
              ),
            ],
          ),

          // عنوان عائم
          Positioned(
            top: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "📡 مواقع الفنيين المباشرة",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
