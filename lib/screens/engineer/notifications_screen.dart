import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'request_details_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "الإشعارات",
          style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: uid == null
          ? _buildEmptyState()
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
                  return _buildEmptyState();
                }

                final docs = snapshot.data!.docs.toList();
                
                // الترتيب محلياً لتجنب خطأ الـ Index من سيرفر فايربيس الذي يخفي الإشعارات
                docs.sort((a, b) {
                  final tA = (a.data() as Map)['created_at'] as Timestamp?;
                  final tB = (b.data() as Map)['created_at'] as Timestamp?;
                  if (tA == null && tB == null) return 0;
                  if (tA == null) return 1;
                  if (tB == null) return -1;
                  return tB.compareTo(tA);
                });

                return ListView.separated(
                  padding: const EdgeInsets.all(15),
                  itemCount: docs.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return _buildNotificationItem(context, doc.id, data);
                  },
                );
              },
            ),
    );
  }

  Widget _buildNotificationItem(BuildContext context, String docId, Map<String, dynamic> item) {
    IconData iconData;
    Color iconColor;

    final type = item['type'] ?? 'alert';
    
    // تحديد الأيقونة واللون حسب نوع الإشعار
    switch (type) {
      case 'request':
        iconData = Icons.handyman_rounded;
        iconColor = Colors.orange;
        break;
      case 'calendar':
        iconData = Icons.event_note_rounded;
        iconColor = Colors.blue;
        break;
      case 'success':
        iconData = Icons.check_circle_rounded;
        iconColor = Colors.green;
        break;
      default:
        iconData = Icons.notifications_active_rounded;
        iconColor = const Color(0xFF1E3A8A);
    }

    String timeStr = "الآن";
    if (item['created_at'] != null) {
      final dt = (item['created_at'] as Timestamp).toDate();
      timeStr = DateFormat('yyyy-MM-dd HH:mm').format(dt);
    }

    return GestureDetector(
      onTap: () async {
        final requestId = item['requestId'];
        
        // 1. Delete notification
        await FirebaseFirestore.instance.collection('notifications').doc(docId).delete();
        
        // 2. Navigate if requestId exists
        if (requestId != null && requestId.toString().isNotEmpty) {
          try {
            final reqDoc = await FirebaseFirestore.instance.collection('maintenance_requests').doc(requestId).get();
            if (reqDoc.exists && context.mounted) {
              final reqData = reqDoc.data() as Map<String, dynamic>;
              Navigator.push(context, MaterialPageRoute(
                builder: (context) => RequestDetailsScreen(
                  requestId: requestId,
                  requestData: reqData,
                ),
              ));
            }
          } catch (e) {
            debugPrint('Error navigating to request: $e');
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // وقت الإشعار
            Text(
              timeStr,
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
            const SizedBox(width: 10),
            // تفاصيل الإشعار
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    item['title'] ?? 'إشعار',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item['body'] ?? '',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.grey[700], fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 15),
            // أيقونة الإشعار
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(iconData, color: iconColor, size: 24),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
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
}