import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LiveTrackingScreen extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const LiveTrackingScreen({super.key, required this.requestId, required this.requestData});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تتبع مسار المهندس'),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("بيانات الطلب غير متاحة"));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final bool isTrackingActive = data['is_tracking_active'] ?? false;
          final GeoPoint? location = data['engineer_location'];

          if (!isTrackingActive || location == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.location_off, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 20),
                  const Text("المهندس لم يبدأ التحرك بعد أو أنهى التتبع.", style: TextStyle(fontSize: 16)),
                ],
              ),
            );
          }

          final currentPos = LatLng(location.latitude, location.longitude);

          // تحريك كاميرا الخريطة لتتبع السيارة فوراً
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _mapController.move(currentPos, _mapController.camera.zoom > 10 ? _mapController.camera.zoom : 16.0);
          });

          return Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: currentPos,
                  initialZoom: 16.0,
                ),
                children: [
                  TileLayer(
                    // استخدام خرائط جوجل المفتوحة للحصول على تصميم الطرق الممتاز
                    urlTemplate: 'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
                    userAgentPackageName: 'com.example.teechrex',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: currentPos,
                        width: 60,
                        height: 60,
                        child: const Icon(Icons.engineering_rounded, color: Colors.blue, size: 45),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: 20,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info, color: Colors.green),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text("المهندس في الطريق حالياً، يتم تحديث الموقع مباشرة.",
                          style: TextStyle(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
