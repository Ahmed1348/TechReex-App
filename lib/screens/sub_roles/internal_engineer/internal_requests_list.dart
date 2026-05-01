import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'internal_request_details.dart';

class InternalRequestsList extends StatelessWidget {
  const InternalRequestsList({super.key});

  String _statusTranslation(String status) {
    if (status == 'open') return 'طلب جديد الموكل إليك';
    if (status == 'in_progress') return 'قيد الإصلاح';
    if (status == 'completed') return 'مكتمل';
    return status;
  }

  Color _statusColor(String status) {
    if (status == 'open') return Colors.blue;
    if (status == 'in_progress') return Colors.orange;
    if (status == 'completed') return Colors.green;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('maintenance_requests')
            .where('assigned_engineer_id', isEqualTo: uid)
            .where('request_type', isEqualTo: 'Internal_Routing')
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
                  Icon(Icons.check_circle_outline, size: 80, color: Colors.grey[300]),
                  const SizedBox(height: 15),
                  Text("لا توجد مهام موكلة إليك حالياً", style: TextStyle(fontSize: 16, color: Colors.grey[600])),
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

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  onTap: () {
                    Navigator.push(context, MaterialPageRoute(
                      builder: (context) => InternalRequestDetails(
                        requestId: doc.id,
                        requestData: data,
                      ),
                    ));
                  },
                  title: Text(data['device_name'] ?? 'جهاز غير معروف', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 5),
                      Text(data['description'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 8),
                      Text("القسم: ${data['device_department'] ?? 'غير محدد'}", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _statusColor(status).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(_statusTranslation(status), style: TextStyle(color: _statusColor(status), fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(height: 5),
                      const Icon(Icons.arrow_back_ios_new, size: 12),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
