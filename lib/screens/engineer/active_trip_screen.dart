import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:permission_handler/permission_handler.dart';

class ActiveTripScreen extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const ActiveTripScreen({super.key, required this.requestId, required this.requestData});

  @override
  State<ActiveTripScreen> createState() => _ActiveTripScreenState();
}

class _ActiveTripScreenState extends State<ActiveTripScreen> {
  bool _isTracking = false;
  StreamSubscription<Position>? _positionStream;

  @override
  void dispose() {
    _stopTracking();
    super.dispose();
  }

  Future<bool> _handleLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الرجاء سحب الشاشة من الأعلى وتشغيل (الموقع GPS) من الجوال نفسه')));
      await Geolocator.openLocationSettings();
      return false;
    }
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم رفض صلاحيات الموقع.')));
        return false;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم رفض صلاحيات الموقع بشكل دائم.')));
      return false;
    }
    return true;
  }

  Future<void> _startTracking() async {
    final hasPermission = await _handleLocationPermission();
    if (!hasPermission) return;

    setState(() => _isTracking = true);

    // تحديث الحالة لتبدأ المستشفى بالتتبع
    await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
      'is_tracking_active': true,
    });

    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation, // أعلى دقة ممكنة مخصصة للتتبع
      distanceFilter: 0, // بث مستمر دون التقييد بأي مسافة (أقصى تردد للموقع)
    );

    DateTime _lastUpdateTime = DateTime.now();
    _positionStream = Geolocator.getPositionStream(locationSettings: locationSettings).listen((Position position) {
      final now = DateTime.now();
      if (now.difference(_lastUpdateTime).inSeconds >= 2) {
        _lastUpdateTime = now;
        FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
          'engineer_location': GeoPoint(position.latitude, position.longitude),
        });
      }
    });
  }

  Future<void> _stopTracking() async {
    if (_positionStream != null) {
      await _positionStream!.cancel();
      _positionStream = null;
    }
    await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
      'is_tracking_active': false,
    });
    if (mounted) {
      setState(() => _isTracking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.requestData;
    return Scaffold(
      appBar: AppBar(title: const Text('بدء الرحلة (تتبع الموقع)'), backgroundColor: const Color(0xFF1E3A8A), foregroundColor: Colors.white),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.engineering_rounded, size: 100, color: _isTracking ? Colors.green : Colors.grey),
              const SizedBox(height: 20),
              Text(
                _isTracking ? 'جاري بث موقعك للمستشفى...' : 'أنت الآن جاهز للتحرك لمقر المستشفى.',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              if (!_isTracking)
                ElevatedButton.icon(
                  onPressed: _startTracking,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('التحرك للموقع وبدء التتبع', style: TextStyle(fontSize: 18)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 60),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _stopTracking,
                  icon: const Icon(Icons.stop),
                  label: const Text('وصلت للموقع (إيقاف التتبع)', style: TextStyle(fontSize: 18)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 60),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
