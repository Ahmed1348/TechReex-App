import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminDevicesTab extends StatefulWidget {
  const AdminDevicesTab({super.key});

  @override
  State<AdminDevicesTab> createState() => _AdminDevicesTabState();
}

class _AdminDevicesTabState extends State<AdminDevicesTab> {
  late Future<QuerySnapshot> _devicesFuture;

  @override
  void initState() {
    super.initState();
    _devicesFuture = FirebaseFirestore.instance.collection('devices').get();
  }

  String _statusText(String status) {
    switch (status) {
      case 'working': return 'يعمل بشكل طبيعي';
      case 'faulty': return 'معطل';
      case 'maintenance': return 'قيد الصيانة';
      default: return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'working': return Colors.green;
      case 'faulty': return Colors.red;
      case 'maintenance': return Colors.orange;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuerySnapshot>(
      future: _devicesFuture,
      builder: (context, devicesSnap) {
        if (devicesSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!devicesSnap.hasData || devicesSnap.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.biotech, size: 80, color: Colors.grey[300]),
                const SizedBox(height: 15),
                const Text("لا توجد أجهزة مسجلة في النظام", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ],
            ),
          );
        }

        final docs = devicesSnap.data!.docs;
        // Group by hospital_id
        final Map<String, List<QueryDocumentSnapshot>> grouped = {};
        for (final doc in docs) {
          final data = doc.data() as Map<String, dynamic>;
          final hid = data['hospital_id'] ?? 'unknown';
          grouped.putIfAbsent(hid, () => []).add(doc);
        }

        return ListView(
          padding: const EdgeInsets.all(15),
          children: [
            // Summary
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF5D8BF4)]),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("${docs.length} جهاز", style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text("إجمالي الأجهزة المسجلة", style: TextStyle(color: Colors.white70, fontSize: 13)),
                      Text("في جميع المستشفيات", style: TextStyle(color: Colors.white54, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
            // Devices List
            ...docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final status = data['status'] ?? 'working';
              final color = _statusColor(status);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.biotech, color: color),
                  ),
                  title: Text(data['name'] ?? '', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text("القسم: ${data['department'] ?? '-'}", textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 3),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                            child: Text(_statusText(status), style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  trailing: data['serial_number'] != null && data['serial_number'].toString().isNotEmpty
                      ? Text("S/N\n${data['serial_number']}", textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Colors.grey[500]))
                      : null,
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
