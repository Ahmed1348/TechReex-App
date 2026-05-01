import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../services/notification_service.dart';

class AdminSupportTab extends StatefulWidget {
  const AdminSupportTab({super.key});

  @override
  State<AdminSupportTab> createState() => _AdminSupportTabState();
}

class _AdminSupportTabState extends State<AdminSupportTab> {
  String _filter = 'open'; // 'open', 'resolved'
  late Stream<QuerySnapshot> _supportStream;

  @override
  void initState() {
    super.initState();
    _supportStream = FirebaseFirestore.instance.collection('support_tickets').snapshots();
  }

  Future<void> _replyAndResolve(BuildContext context, String ticketId, String userId, String message) async {
    final replyCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الرد على التذكرة وتسويتها', textAlign: TextAlign.right),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('الرسالة الأصلية:', textAlign: TextAlign.right, style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 5),
            Text(message, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            TextField(
              controller: replyCtrl,
              maxLines: 3,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                hintText: 'اكتب ردك هنا...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('إرسال الدعم وإغلاق التذكرة', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && replyCtrl.text.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('support_tickets').doc(ticketId).update({
          'status': 'resolved',
          'admin_reply': replyCtrl.text,
          'resolved_at': FieldValue.serverTimestamp(),
        });

        // إرسال إشعار للمستخدم
        await NotificationService.sendNotification(
          targetUserId: userId,
          title: "تم الرد على تذكرتك",
          body: "فريق الدعم الفني: ${replyCtrl.text}",
          requestId: ticketId,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حل التذكرة بنجاح!', textAlign: TextAlign.right), backgroundColor: Colors.green));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e', textAlign: TextAlign.right), backgroundColor: Colors.red));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Filter bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          color: Colors.grey[50],
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _filterChip("التذاكر المفتوحة", 'open'),
              const SizedBox(width: 10),
              _filterChip("المحلولة مسبقاً", 'resolved'),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _supportStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.mark_email_read_outlined, size: 80, color: Colors.grey[300]),
                      const SizedBox(height: 15),
                      const Text("لا توجد تذاكر دعم في النظام", style: TextStyle(color: Colors.grey, fontSize: 16)),
                    ],
                  ),
                );
              }

              final allDocs = snapshot.data!.docs;
              final filteredDocs = allDocs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return data['status'] == _filter;
              }).toList();

              if (filteredDocs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.mark_email_read_outlined, size: 80, color: Colors.grey[300]),
                      const SizedBox(height: 15),
                      Text(_filter == 'open' ? "لا توجد شكاوى أو استفسارات مفتوحة" : "لم يتم حل أي تذاكر بعد", style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                    ],
                  ),
                );
              }

              final tickets = filteredDocs..sort((a, b) {
                final d1 = (a.data() as Map)['created_at'] as Timestamp?;
                final d2 = (b.data() as Map)['created_at'] as Timestamp?;
                if (d1 == null && d2 == null) return 0;
                if (d1 == null) return 1;
                if (d2 == null) return -1;
                return d2.compareTo(d1);
              });

              return ListView.builder(
                padding: const EdgeInsets.all(15),
                itemCount: tickets.length,
                itemBuilder: (context, index) {
                  final ticket = tickets[index].data() as Map<String, dynamic>;
                  final userId = ticket['user_id'] ?? '';
                  final message = ticket['message'] ?? '';
                  final reply = ticket['admin_reply'];

                  return Card(
                    margin: const EdgeInsets.only(bottom: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          FutureBuilder<DocumentSnapshot>(
                            future: FirebaseFirestore.instance.collection('users').doc(userId).get(),
                            builder: (ctx, userSnap) {
                              if (!userSnap.hasData) return const Text("جار جلب بيانات المستخدم...", textAlign: TextAlign.right);
                              if (!userSnap.data!.exists) return const Text("مستخدم محذوف", textAlign: TextAlign.right, style: TextStyle(color: Colors.red));
                              final userData = userSnap.data!.data() as Map<String, dynamic>;
                              final name = userData['full_name'] ?? userData['hospital_name'] ?? 'مستخدم';
                              final role = userData['role'] == 'engineer' ? 'مهندس' : 'مستشفى';
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text("$name ($role)", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A), fontSize: 15)),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.person, color: Color(0xFF1E3A8A), size: 18),
                                ],
                              );
                            },
                          ),
                          const Divider(),
                          const Text("رسالة الشكوى/الاستفسار:", style: TextStyle(color: Colors.grey, fontSize: 12), textAlign: TextAlign.right),
                          const SizedBox(height: 5),
                          Text(message, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14)),
                          const SizedBox(height: 15),
                          
                          if (_filter == 'open')
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () => _replyAndResolve(context, tickets[index].id, userId, message),
                                icon: const Icon(Icons.reply_all_rounded, color: Colors.white),
                                label: const Text('الرد وإغلاق التذكرة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5D8BF4)),
                              ),
                            )
                          else if (reply != null)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: Colors.green[50], borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.green[200]!)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text("رد الإدارة", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
                                      SizedBox(width: 5),
                                      Icon(Icons.check_circle, color: Colors.green, size: 16),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(reply, textAlign: TextAlign.right),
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
        ),
      ],
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1E3A8A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? const Color(0xFF1E3A8A) : Colors.grey[300]!),
        ),
        child: Text(label, style: TextStyle(color: selected ? Colors.white : Colors.grey[700], fontWeight: FontWeight.bold, fontSize: 13)),
      ),
    );
  }
}
