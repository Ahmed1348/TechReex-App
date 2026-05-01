import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class AdminRequestDetailsScreen extends StatelessWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const AdminRequestDetailsScreen({super.key, required this.requestId, required this.requestData});

  Future<void> _cancelRequest(BuildContext context) async {
    final reasonCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إلغاء الطلب إدارياً', textAlign: TextAlign.right, style: TextStyle(color: Colors.red)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('تحذير: سيتم إلغاء هذا الطلب بشكل نهائي. الرجاء كتابة سبب الإلغاء ليظهر للمستخدمين.', textAlign: TextAlign.right),
            const SizedBox(height: 15),
            TextField(
              controller: reasonCtrl,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(hintText: 'سبب الإلغاء الإداري...', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('تأكيد الإلغاء', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && reasonCtrl.text.isNotEmpty) {
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(requestId).update({
        'status': 'cancelled_by_admin',
        'cancellation_reason': reasonCtrl.text,
        'cancelled_at': FieldValue.serverTimestamp(),
      });

      final chatId = requestData['chat_id'];
      if (chatId != null) {
        await FirebaseFirestore.instance.collection('chats').doc(chatId).collection('messages').add({
          'text': '⚠️ تم إلغاء الطلب من قبل الإدارة. السبب: ${reasonCtrl.text}',
          'sender_id': 'system',
          'sender_name': 'إدارة النظام',
          'sender_role': 'system',
          'created_at': FieldValue.serverTimestamp(),
        });
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إلغاء الطلب بنجاح'), backgroundColor: Colors.orange));
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = requestData['status'] ?? 'open';
    final hasChat = requestData['chat_id'] != null;

    return DefaultTabController(
      length: hasChat ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('رقابة طلب الصيانة'),
          centerTitle: true,
          backgroundColor: const Color(0xFF1E3A8A),
          foregroundColor: Colors.white,
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white54,
            indicatorColor: Colors.white,
            tabs: [
              const Tab(text: 'تفاصيل الطلب', icon: Icon(Icons.info_outline)),
              if (hasChat) const Tab(text: 'سجل المحادثة', icon: Icon(Icons.forum_outlined)),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildDetailsTab(context, status),
            if (hasChat) _buildChatTab(requestData['chat_id']),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsTab(BuildContext context, String status) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (status != 'cancelled_by_admin' && status != 'completed')
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _cancelRequest(context),
                  icon: const Icon(Icons.block, color: Colors.white),
                  label: const Text('إلغاء الطلب (إجراء رقابي)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                ),
              ),
            const SizedBox(height: 15),

            // صور الجهاز والعطل
            if (requestData['device_image_url'] != null || requestData['device_image_base64'] != null || requestData['fault_image_url'] != null || requestData['fault_image_base64'] != null)
              SizedBox(
                height: 150,
                child: Row(
                  children: [
                    if (requestData['device_image_url'] != null || requestData['device_image_base64'] != null)
                      Expanded(
                        child: Column(
                          children: [
                            const Text("صورة الجهاز", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(10), child: requestData['device_image_base64'] != null ? Image.memory(base64Decode(requestData['device_image_base64']), fit: BoxFit.cover) : Image.network(requestData['device_image_url'], fit: BoxFit.cover))),
                          ],
                        ),
                      ),
                    if ((requestData['device_image_url'] != null || requestData['device_image_base64'] != null) && (requestData['fault_image_url'] != null || requestData['fault_image_base64'] != null))
                      const SizedBox(width: 10),
                    if (requestData['fault_image_url'] != null || requestData['fault_image_base64'] != null)
                      Expanded(
                        child: Column(
                          children: [
                            const Text("صورة العطل", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
                            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(10), child: requestData['fault_image_base64'] != null ? Image.memory(base64Decode(requestData['fault_image_base64']), fit: BoxFit.cover) : Image.network(requestData['fault_image_url'], fit: BoxFit.cover))),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 20),

            _detailSection(Icons.local_hospital, "المستشفى الطالِب", requestData['hospital_name'] ?? 'مستشفى غير محدد'),
            _detailSection(Icons.biotech, "اسم الجهاز", requestData['device_name'] ?? '-'),
            _detailSection(Icons.description, "العطل ووصفه", requestData['description'] ?? '-'),
            
            if (requestData['assigned_engineer_name'] != null) ...[
              const Divider(height: 40),
              const Text("تفاصيل المهندس والعرض الفني:", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 15),
              _detailSection(Icons.engineering, "المهندس المسند", requestData['assigned_engineer_name']),
              if (requestData['accepted_offer_text'] != null)
                _detailSection(Icons.attach_money, "تفاصيل العرض", requestData['accepted_offer_text']),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailSection(IconData icon, String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 8)],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF5D8BF4)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(fontSize: 15)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatTab(String chatId) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          color: Colors.orange[50],
          child: const Text(
            "⚠️ هذه المحادثة بين المستشفى والمهندس. أنت ترى هذا السجل لغرض الرقابة وحل النزاعات فقط ولا يمكنك الرد.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('chats')
                .doc(chatId)
                .collection('messages')
                .orderBy('created_at', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("لا توجد رسائل"));

              return ListView.builder(
                padding: const EdgeInsets.all(15),
                reverse: true,
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  final msg = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                  final isSystem = msg['sender_role'] == 'system';
                  final senderRole = msg['sender_role'] == 'hospital' ? 'المستشفى' : (msg['sender_role'] == 'engineer' ? 'المهندس' : 'النظام');
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 15),
                    alignment: isSystem ? Alignment.center : (msg['sender_role'] == 'hospital' ? Alignment.centerRight : Alignment.centerLeft),
                    child: Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSystem ? Colors.amber[100] : (msg['sender_role'] == 'hospital' ? Colors.blue[50] : Colors.grey[100]),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isSystem ? Colors.orange : Colors.transparent),
                      ),
                      child: Column(
                        crossAxisAlignment: isSystem ? CrossAxisAlignment.center : CrossAxisAlignment.end,
                        children: [
                          Text(msg['sender_name'] ?? senderRole, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: isSystem ? Colors.orange[800] : Colors.grey[700])),
                          const SizedBox(height: 5),
                          Text(msg['text'] ?? '', style: const TextStyle(fontSize: 14)),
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
}
