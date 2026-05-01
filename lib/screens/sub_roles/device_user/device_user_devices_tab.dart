import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../hospital/device_details_screen.dart';

class DeviceUserDevicesTab extends StatefulWidget {
  const DeviceUserDevicesTab({super.key});

  @override
  State<DeviceUserDevicesTab> createState() => _DeviceUserDevicesTabState();
}

class _DeviceUserDevicesTabState extends State<DeviceUserDevicesTab> {
  String? _hospitalId;
  String? _department;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserConfig();
  }

  Future<void> _loadUserConfig() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      setState(() {
        _hospitalId = doc.data()?['parent_hospital_id'];
        _department = doc.data()?['department'];
        _isLoading = false;
      });
    }
  }

  String _statusText(String status) {
    if (status == 'working') return 'يعمل';
    if (status == 'faulty') return 'خارج الخدمة';
    return status;
  }

  Color _statusColor(String status) {
    if (status == 'working' || status == 'يعمل') return Colors.green;
    if (status == 'faulty' || status == 'خارج الخدمة') return Colors.red;
    return Colors.orange;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_hospitalId == null || _department == null) {
      return const Scaffold(body: Center(child: Text("معلومات الحساب غير مكتملة")));
    }

    return Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('devices')
              .where('hospital_id', isEqualTo: _hospitalId)
              .where('department', isEqualTo: _department)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.biotech, size: 80, color: Colors.grey[300]),
                    const SizedBox(height: 15),
                    Text("لا توجد أجهزة مضافة لقسمك بعد", style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                  ],
                ),
              );
            }

            final docs = snapshot.data!.docs.toList();
            
            docs.sort((a, b) {
              final dataA = a.data() as Map<String, dynamic>;
              final dataB = b.data() as Map<String, dynamic>;
              final t1 = dataA['added_at'] as Timestamp?;
              final t2 = dataB['added_at'] as Timestamp?;
              if (t1 == null && t2 == null) return 0;
              if (t1 == null) return 1;
              if (t2 == null) return -1;
              return t2.compareTo(t1);
            });

            return ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final doc = docs[index];
                final data = doc.data() as Map<String, dynamic>;
                final status = data['status'] ?? 'working';

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => DeviceDetailsScreen(
                        deviceId: doc.id,
                        deviceName: data['name'] ?? '',
                      )),
                    ),
                    title: Text(data['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("القسم: ${data['department'] ?? ''}", style: TextStyle(color: Colors.grey[600])),
                        Text(_statusText(status), style: TextStyle(color: _statusColor(status), fontSize: 12, fontWeight: FontWeight.w500)),
                      ],
                    ),
                    trailing: const Icon(Icons.arrow_back_ios_new, size: 14, color: Colors.grey),
                    leading: Icon(Icons.biotech, color: _statusColor(status)),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
