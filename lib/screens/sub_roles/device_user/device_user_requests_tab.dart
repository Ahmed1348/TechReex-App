import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// Note: We don't import request_review_screen because they shouldn't see offers/financial info.
import 'user_create_request_screen.dart';

class DeviceUserRequestsTab extends StatelessWidget {
  const DeviceUserRequestsTab({super.key});

  String _statusTranslation(String status) {
    if (status == 'open') return 'مفتوح (بانتظار المدير)';
    if (status == 'in_progress') return 'جاري التنفيذ';
    if (status == 'completed') return 'مكتمل';
    return status;
  }

  Color _statusColor(String status) {
    if (status == 'open') return Colors.orange;
    if (status == 'in_progress') return Colors.blue;
    if (status == 'completed') return Colors.green;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: StreamBuilder<QuerySnapshot>(
          // نجلب فقط الطلبات التي أنشأها هذا المستخدم تحديداً
          stream: FirebaseFirestore.instance
              .collection('maintenance_requests')
              .where('created_by_uid', isEqualTo: uid)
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
                    Icon(Icons.assignment_outlined, size: 80, color: Colors.grey[300]),
                    const SizedBox(height: 15),
                    Text("لا توجد طلبات صيانة سابقة لك", style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                  ],
                ),
              );
            }

            final docs = snapshot.data!.docs.toList();
            docs.sort((a, b) {
              final t1 = a['created_at'] as Timestamp?;
              final t2 = b['created_at'] as Timestamp?;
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
                final status = data['status'] ?? 'open';
                final rType = data['request_type'] ?? '';

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(data['device_name'] ?? 'جهاز غير معروف', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: _statusColor(status).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(_statusTranslation(status), style: TextStyle(color: _statusColor(status), fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(data['description'] ?? '', style: TextStyle(color: Colors.grey[700])),
                        const SizedBox(height: 10),
                        if (rType == 'Pending_Admin')
                          const Text("الطلب قيد المراجعة بواسطة إدارة المستشفى", style: TextStyle(color: Colors.orange, fontSize: 12))
                        else if (status == 'in_progress')
                          const Text("يقوم الفني بعمله حالياً", style: TextStyle(color: Colors.blue, fontSize: 12))
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const UserCreateRequestScreen()));
        },
        backgroundColor: const Color(0xFF1E3A8A),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("طلب صيانة", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
