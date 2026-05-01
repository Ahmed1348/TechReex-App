import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'request_offers_screen.dart';
import 'completion_review_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("الإشعارات والتنبيهات", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: uid == null 
        ? const Center(child: Text("يرجى تسجيل الدخول"))
        : StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('notifications')
                .where('targetUserId', isEqualTo: uid)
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
                      Icon(Icons.notifications_off_outlined, size: 80, color: Colors.grey[300]),
                      const SizedBox(height: 15),
                      const Text("لا توجد إشعارات حالياً", style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                );
              }

              var docs = snapshot.data!.docs.toList();
              
              // الترتيب محلياً لتجنب مشاكل الفهرس (Index) في الفايربيس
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

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                separatorBuilder: (context, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data() as Map<String, dynamic>;
                  return _buildNotificationCard(context, doc.id, data);
                },
              );
            },
          ),
    );
  }

  Widget _buildNotificationCard(BuildContext context, String docId, Map<String, dynamic> data) {
    String timeStr = "الآن";
    if (data['created_at'] != null) {
      final dt = (data['created_at'] as Timestamp).toDate();
      timeStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
    }

    return GestureDetector(
      onTap: () async {
        final requestId = data['requestId'];
        
        // 1. Delete notification
        await FirebaseFirestore.instance.collection('notifications').doc(docId).delete();
        
        // 2. Navigate if requestId exists
        if (requestId != null && requestId.toString().isNotEmpty) {
          try {
            final reqDoc = await FirebaseFirestore.instance.collection('maintenance_requests').doc(requestId).get();
            if (reqDoc.exists && context.mounted) {
              final reqData = reqDoc.data() as Map<String, dynamic>;
              final status = reqData['status'] ?? 'open';
              
              if (status == 'pending_hospital_approval') {
                Navigator.push(context, MaterialPageRoute(
                  builder: (context) => CompletionReviewScreen(requestId: requestId, requestData: reqData),
                ));
              } else {
                Navigator.push(context, MaterialPageRoute(
                  builder: (context) => RequestOffersScreen(requestId: requestId, deviceName: reqData['device_name'] ?? ''),
                ));
              }
            }
          } catch (e) {
            debugPrint('Error navigating to request: $e');
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey[200]!),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))
          ],
        ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // أيقونة الحالة
          CircleAvatar(
            backgroundColor: const Color(0xFF1E3A8A).withOpacity(0.1),
            child: const Icon(Icons.notifications_active, color: Color(0xFF1E3A8A), size: 20),
          ),
          const SizedBox(width: 15),
          // نصوص الإشعار
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  data['title'] ?? 'تنبيه',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 5),
                Text(
                  data['body'] ?? '',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: Colors.grey[600], fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  timeStr,
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}