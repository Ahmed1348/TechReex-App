import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timeago/timeago.dart' as timeago;

class AdminNotificationsScreen extends StatefulWidget {
  final String userRole;
  final Map<String, dynamic> permissions;

  const AdminNotificationsScreen({
    super.key,
    required this.userRole,
    required this.permissions,
  });

  @override
  State<AdminNotificationsScreen> createState() => _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  final _currentUser = FirebaseAuth.instance.currentUser!;

  bool _hasPermissionForType(String type) {
    if (widget.userRole == 'admin') return true;

    if (type == 'new_user') {
      return widget.permissions['verify_engineers'] == true || widget.permissions['verify_hospitals'] == true;
    }
    if (type == 'new_request' || type == 'offer_accepted') {
      return widget.permissions['monitor_live_requests'] == true || widget.permissions['manage_active_tasks'] == true;
    }
    if (type == 'dispute' || type == 'support') {
      return widget.permissions['manage_disputes'] == true || widget.permissions['chat_support'] == true;
    }
    return false; // Default: hide if unrecognized
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'new_user': return Icons.person_add_alt_1_rounded;
      case 'new_request': return Icons.build_circle_outlined;
      case 'offer_accepted': return Icons.handshake_rounded;
      case 'dispute': return Icons.warning_rounded;
      case 'support': return Icons.support_agent_rounded;
      default: return Icons.notifications_rounded;
    }
  }

  Color _getColorForType(String type) {
    switch (type) {
      case 'new_user': return Colors.green;
      case 'new_request': return Colors.blue;
      case 'offer_accepted': return Colors.teal;
      case 'dispute': return Colors.red;
      case 'support': return Colors.orange;
      default: return const Color(0xFF1E3A8A);
    }
  }

  Future<void> _markAsRead(String docId, List<dynamic> currentReadBy) async {
    if (!currentReadBy.contains(_currentUser.uid)) {
      await FirebaseFirestore.instance.collection('admin_notifications').doc(docId).update({
        'readBy': FieldValue.arrayUnion([_currentUser.uid])
      });
    }
  }

  @override
  void initState() {
    super.initState();
    timeago.setLocaleMessages('ar', timeago.ArMessages());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text("مركز الإشعارات"),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('admin_notifications')
            .orderBy('created_at', descending: true)
            .limit(100)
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
                  Icon(Icons.notifications_off_outlined, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 15),
                  Text("لا توجد إشعارات حالياً", style: TextStyle(color: Colors.grey[600], fontSize: 18)),
                ],
              ),
            );
          }

          // تصفية الإشعارات بناءً على الصلاحيات
          final docs = snapshot.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final type = data['type'] ?? '';
            return _hasPermissionForType(type);
          }).toList();

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 15),
                  Text("لا توجد إشعارات مخصصة لصلاحياتك", style: TextStyle(color: Colors.grey[600], fontSize: 18)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              
              final type = data['type'] ?? '';
              final title = data['title'] ?? 'إشعار';
              final body = data['body'] ?? '';
              final createdAt = data['created_at'] as Timestamp?;
              final readBy = (data['readBy'] as List<dynamic>?) ?? [];
              final isRead = readBy.contains(_currentUser.uid);
              
              final timeString = createdAt != null ? timeago.format(createdAt.toDate(), locale: 'ar') : '';

              return GestureDetector(
                onTap: () {
                  _markAsRead(doc.id, readBy);
                  // يمكن إضافة منطق للانتقال لشاشة معينة بناءً على type و referenceId
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: isRead ? Colors.white : Colors.blue[50],
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: isRead ? Colors.transparent : Colors.blue[200]!, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Row(
                    children: [
                      if (!isRead)
                        Container(
                          width: 10, height: 10,
                          margin: const EdgeInsets.only(left: 10),
                          decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                        ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _getColorForType(type).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(_getIconForType(type), color: _getColorForType(type), size: 28),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(title,
                                    style: TextStyle(
                                      fontWeight: isRead ? FontWeight.bold : FontWeight.w900,
                                      fontSize: 15,
                                      color: const Color(0xFF1E3A8A)
                                    )
                                  ),
                                ),
                                Text(timeString, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(body, style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.4)),
                          ],
                        ),
                      ),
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
