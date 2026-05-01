import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/notification_service.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherPartyName; // اسم الطرف الآخر
  final String deviceName;
  final bool isEmbedded; // عند التضمين داخل صفحة تحتوي AppBar

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.otherPartyName,
    required this.deviceName,
    this.isEmbedded = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _currentUser = FirebaseAuth.instance.currentUser!;
  bool _isSending = false;
  late Stream<QuerySnapshot> _messagesStream;

  @override
  void initState() {
    super.initState();
    _messagesStream = FirebaseFirestore.instance
        .collection('chats')
        .doc(widget.chatId)
        .collection('messages')
        .orderBy('created_at', descending: false)
        .snapshots();
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      // جلب اسم المستخدم الحالي
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
      final senderName = userDoc.data()?['full_name'] ?? userDoc.data()?['hospital_name'] ?? 'مستخدم';
      final senderRole = userDoc.data()?['role'] ?? '';

      await FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add({
        'text': text,
        'sender_id': _currentUser.uid,
        'sender_name': senderName,
        'sender_role': senderRole,
        'created_at': FieldValue.serverTimestamp(),
      });

      // تحديث آخر رسالة في وثيقة المحادثة
      await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).update({
        'last_message': text,
        'last_message_at': FieldValue.serverTimestamp(),
        'last_sender_name': senderName,
      });

      // إرسال إشعار للطرف الآخر
      try {
        final chatDocSnapshot = await FirebaseFirestore.instance.collection('chats').doc(widget.chatId).get();
        final chatData = chatDocSnapshot.data();
        if (chatData != null) {
          String? otherUserId;
          if (chatData['is_admin_chat'] == true) {
            otherUserId = (_currentUser.uid == chatData['admin_id']) ? chatData['user_id'] : chatData['admin_id'];
          } else {
            otherUserId = (_currentUser.uid == chatData['hospital_id']) ? chatData['engineer_id'] : chatData['hospital_id'];
          }
          
          if (otherUserId != null) {
            String notificationTitle;
            if (chatData['is_admin_chat'] == true) {
              if (_currentUser.uid == chatData['admin_id']) {
                notificationTitle = 'رسالة هامة من الإدارة العامة 👑';
              } else {
                notificationTitle = 'رد على الإدارة من $senderName';
              }
            } else {
              notificationTitle = 'رسالة جديدة من $senderName';
            }

            await NotificationService.sendNotification(
              targetUserId: otherUserId,
              title: notificationTitle,
              body: text,
              requestId: widget.chatId,
            );
          }
        }
      } catch (e) {
        debugPrint("Error sending chat notification: $e");
      }

      // Scroll to bottom
      await Future.delayed(const Duration(milliseconds: 100));
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطأ في الإرسال: $e", textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: widget.isEmbedded ? null : AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(widget.otherPartyName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
            Text("جهاز: ${widget.deviceName}", style: const TextStyle(fontSize: 11, color: Colors.white60)),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(left: 10),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.engineering, color: Colors.white, size: 20),
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط معلومات المحادثة (Floating Glass Pill)
          Container(
            margin: const EdgeInsets.only(top: 10, left: 20, right: 20, bottom: 5),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))
              ],
              border: Border.all(color: Colors.blue.withOpacity(0.1)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    "محادثة صيانة - ${widget.deviceName}",
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.blue[800], fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.build_circle_rounded, color: Colors.blue[600], size: 18),
              ],
            ),
          ),

          // Messages
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _messagesStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, size: 60, color: Colors.grey[300]),
                        const SizedBox(height: 10),
                        Text("ابدأ المحادثة والتفاوض", style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  );
                }

                final messages = snapshot.data!.docs;

                // Auto scroll when new message arrives
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.only(left: 15, right: 15, bottom: 20, top: 10),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final data = messages[index].data() as Map<String, dynamic>;
                    final isMe = data['sender_id'] == _currentUser.uid;
                    final time = (data['created_at'] as Timestamp?)?.toDate();

                    return _buildMessageBubble(
                      text: data['text'] ?? '',
                      senderName: data['sender_name'] ?? '',
                      senderRole: data['sender_role'] ?? '',
                      isMe: isMe,
                      time: time,
                    );
                  },
                );
              },
            ),
          ),

          // Input field (Modern Floating Pill)
          Container(
            margin: const EdgeInsets.only(left: 15, right: 15, bottom: 20, top: 5),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 15, offset: const Offset(0, 5))
              ],
            ),
            child: Row(
              children: [
                // Send button
                GestureDetector(
                  onTap: _sendMessage,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _isSending
                            ? [Colors.grey, Colors.grey.shade400]
                            : [const Color(0xFF1E3A8A), const Color(0xFF5D8BF4)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: _isSending ? [] : [
                        BoxShadow(color: const Color(0xFF5D8BF4).withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 3))
                      ],
                    ),
                    child: Icon(
                      _isSending ? Icons.hourglass_top : Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Text field
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    maxLines: 4,
                    minLines: 1,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      hintText: "اكتب رسالتك هنا...",
                      hintTextDirection: TextDirection.rtl,
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble({
    required String text,
    required String senderName,
    required String senderRole,
    required bool isMe,
    DateTime? time,
  }) {
    // 1. رسائل النظام (System Messages)
    if (senderRole == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.blueGrey.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black87, fontSize: 12, fontWeight: FontWeight.bold, height: 1.5),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.info_outline_rounded, color: Colors.blueGrey, size: 16),
              ],
            ),
          ),
        ),
      );
    }

    // 2. رسائل المستخدمين العادية
    final isEngineer = senderRole == 'engineer';
    final roleColor = isEngineer ? const Color(0xFF5D8BF4) : const Color(0xFF1E3A8A);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (isMe) const SizedBox(width: 40), // إزاحة لتجنب التصاق الرسائل الطويلة بالحافة
          
          Flexible(
            child: Column(
              crossAxisAlignment: isMe ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                if (!isMe)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, right: 8),
                    child: Text(
                      senderName, 
                      style: TextStyle(fontSize: 11, color: roleColor, fontWeight: FontWeight.bold)
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: isMe 
                        ? const LinearGradient(colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)], begin: Alignment.topLeft, end: Alignment.bottomRight)
                        : const LinearGradient(colors: [Colors.white, Colors.white]),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: isMe ? const Radius.circular(4) : const Radius.circular(20),
                      bottomRight: isMe ? const Radius.circular(20) : const Radius.circular(4),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isMe ? const Color(0xFF1E3A8A).withOpacity(0.2) : Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Text(
                    text, 
                    textAlign: TextAlign.right, 
                    style: TextStyle(color: isMe ? Colors.white : Colors.black87, fontSize: 14, height: 1.5)
                  ),
                ),
                if (time != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 8, right: 8),
                    child: Text(
                      "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}",
                      style: TextStyle(fontSize: 10, color: Colors.grey[500], fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
          
          if (!isMe) const SizedBox(width: 40),
        ],
      ),
    );
  }
}
