import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'chat_screen.dart';

class ChatsListTab extends StatelessWidget {
  const ChatsListTab({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return const Center(child: Text("غير مسجل الدخول"));

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('users').doc(currentUser.uid).get(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
            return const Center(child: Text("خطأ في تحميل بيانات المستخدم"));
          }

          final role = userSnapshot.data!['role'];
          final isEngineer = role == 'engineer';
          final filterField = isEngineer ? 'engineer_id' : 'hospital_id';

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('chats')
                .where(filterField, isEqualTo: currentUser.uid)
                // We don't use orderBy here to avoid requiring a manual Firestore Composite Index
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
               return Center(child: Text("خطأ: ${snapshot.error}", style: const TextStyle(color: Colors.red)));
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey[300]),
                      const SizedBox(height: 15),
                      const Text("لا توجد محادثات نشطة", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text("سيتم فتح المحادثة بعد قبول العرض", style: TextStyle(color: Colors.grey[500])),
                    ],
                  ),
                );
              }

              // ترتيب المحادثات محلياً لتجنب مشاكل الـ Index في Firestore
              final chats = snapshot.data!.docs;
              final sortedChats = chats.toList()..sort((a,b) {
                   final aData = a.data() as Map<String, dynamic>;
                   final bData = b.data() as Map<String, dynamic>;
                   final aTime = aData['last_message_at'] as Timestamp?;
                   final bTime = bData['last_message_at'] as Timestamp?;
                   if (aTime == null && bTime == null) return 0;
                   if (aTime == null) return 1;
                   if (bTime == null) return -1;
                   return bTime.compareTo(aTime); // الأحدث أولاً
              });

              return ListView.builder(
                padding: const EdgeInsets.all(15),
                itemCount: sortedChats.length,
                itemBuilder: (context, index) {
                  final chatDoc = sortedChats[index];
                  final data = chatDoc.data() as Map<String, dynamic>;
                  final otherPartyName = isEngineer ? data['hospital_name'] : data['engineer_name'];
                  final deviceName = data['device_name'] ?? '';
                  final lastMessage = data['last_message'] ?? 'اضغط مقروءة للبدء';
                  final lastMessageAt = data['last_message_at'] as Timestamp?;
                  
                  String timeText = '';
                  if (lastMessageAt != null) {
                    final date = lastMessageAt.toDate();
                    timeText = "${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChatScreen(
                              chatId: chatDoc.id,
                              otherPartyName: otherPartyName ?? 'مستخدم',
                              deviceName: deviceName,
                            ),
                          ),
                        );
                      },
                      leading: CircleAvatar(
                        backgroundColor: isEngineer ? Colors.red[50] : Colors.blue[50],
                        radius: 25,
                        child: Icon(
                          isEngineer ? Icons.local_hospital : Icons.engineering,
                          color: isEngineer ? Colors.red : Colors.blue,
                        ),
                      ),
                      title: Text(
                        otherPartyName ?? 'مستخدم',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A)),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const SizedBox(height: 4),
                          Text("جهاز: $deviceName", textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: Colors.green[700], fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(lastMessage, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Colors.grey[500])),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (timeText.isNotEmpty)
                            Text(timeText, style: TextStyle(fontSize: 11, color: Colors.grey[400])),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
