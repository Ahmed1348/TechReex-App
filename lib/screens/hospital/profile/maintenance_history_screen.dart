import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MaintenanceHistoryScreen extends StatelessWidget {
  const MaintenanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('سجل عمليات الصيانة'),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('maintenance_requests')
            .where('hospital_id', isEqualTo: uid)
            .where('status', isEqualTo: 'completed') // أرشيف المكتمل فقط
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
                  Icon(Icons.history_toggle_off, size: 80, color: Colors.grey[300]),
                  const SizedBox(height: 20),
                  Text("الأرشيف فارغ", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                  const SizedBox(height: 10),
                  Text("ليس لديك طلبات صيانة سابقة ومكتملة حتى الآن", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            );
          }

          var docs = snapshot.data!.docs.toList();
          docs.sort((a, b) {
            final Map<String, dynamic> dataA = a.data() as Map<String, dynamic>;
            final Map<String, dynamic> dataB = b.data() as Map<String, dynamic>;
            final t1 = dataA['created_at'] as Timestamp?;
            final t2 = dataB['created_at'] as Timestamp?;
            if (t1 == null && t2 == null) return 0;
            if (t1 == null) return 1;
            if (t2 == null) return -1;
            return t2.compareTo(t1);
          });

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final deviceName = data['device_name'] ?? 'جهاز غير معروف';
              final faultType = data['fault_type'] ?? 'عطل';
              final engineer = data['assigned_engineer_name'] ?? 'غير معروف';

              return Container(
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF101828), Color(0xFF1E1B4B), Color(0xFF172554)], // Theme gradient
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
                          child: Container(
                            height: 100,
                            width: double.infinity,
                            color: Colors.black26,
                            child: const Icon(Icons.check_circle_outline, size: 50, color: Colors.white24),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: const Color(0xFF2EBA8A), borderRadius: BorderRadius.circular(6)), // Green completed marker
                            child: const Text("مكتملة", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(deviceName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(Icons.build, size: 16, color: Colors.white54),
                                const SizedBox(width: 8),
                                Expanded(child: Text("العطل: $faultType", style: const TextStyle(color: Colors.white70, fontSize: 14))),
                              ],
                            ),
                            const SizedBox(height: 15),
                            const Divider(color: Colors.white24),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.engineering, color: Color(0xFF5D8BF4), size: 16),
                                const SizedBox(width: 8),
                                Text("نُفذت بواسطة: $engineer", style: const TextStyle(color: Color(0xFF5D8BF4), fontWeight: FontWeight.bold, fontSize: 14)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
