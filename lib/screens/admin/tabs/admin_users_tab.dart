import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import '../../chat/chat_screen.dart';

class AdminUsersTab extends StatefulWidget {
  final String userRole;
  const AdminUsersTab({super.key, required this.userRole});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  String _filter = 'all'; // 'all', 'engineer', 'hospital'
  late Stream<QuerySnapshot> _usersStream;

  @override
  void initState() {
    super.initState();
    _usersStream = FirebaseFirestore.instance.collection('users').where('status', whereIn: ['active', 'suspended']).snapshots();
  }

  Future<void> _toggleStatus(BuildContext context, String uid, String name, String currentStatus) async {
    final newStatus = currentStatus == 'active' ? 'suspended' : 'active';
    await FirebaseFirestore.instance.collection('users').doc(uid).update({'status': newStatus});
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(newStatus == 'active' ? "تم إعادة تفعيل الحساب" : "تم تعليق الحساب", textAlign: TextAlign.right),
            backgroundColor: newStatus == 'active' ? Colors.green : Colors.orange),
      );
    }
  }

  Future<void> _deleteUser(BuildContext context, String uid, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("تأكيد الحذف", textAlign: TextAlign.right),
        content: Text("هل تريد حذف المستخدم: $name نهائياً؟", textAlign: TextAlign.right),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("إلغاء")),
          ElevatedButton(onPressed: () => Navigator.pop(c, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text("حذف نهائي")),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم حذف المستخدم", textAlign: TextAlign.right), backgroundColor: Colors.red));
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
              _filterChip("الكل", 'all'),
              const SizedBox(width: 8),
              _filterChip("المهندسون", 'engineer'),
              const SizedBox(width: 8),
              _filterChip("المستشفيات", 'hospital'),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _usersStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(child: Text("لا يوجد مستخدمون", style: TextStyle(color: Colors.grey[600])));
              }

              final allUsers = snapshot.data!.docs;
              final users = allUsers.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                if (_filter == 'all') return true;
                return data['role'] == _filter;
              }).toList();

              if (users.isEmpty) {
                return Center(child: Text("لا توجد نتائج مطابقة", style: TextStyle(color: Colors.grey[600])));
              }
              return ListView.builder(
                padding: const EdgeInsets.all(15),
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final doc = users[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final isEngineer = data['role'] == 'engineer';
                  final name = data['full_name'] ?? data['hospital_name'] ?? 'بدون اسم';
                  final status = data['status'] ?? 'active';
                  final isSuspended = status == 'suspended';
                  final rating = data['rating'] != null ? (data['rating'] is int ? (data['rating'] as int).toDouble() : data['rating']) : 0.0;
                  final additionalSkills = (data['additional_skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isSuspended ? Colors.grey[50] : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
                      border: isSuspended ? Border.all(color: Colors.orange[200]!) : null,
                    ),
                    child: InkWell(
                      onTap: widget.userRole == 'admin' ? () => _showUserProfile(context, doc.id, data) : null,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              backgroundColor: isEngineer ? Colors.blue[50] : Colors.red[50],
                              child: Icon(isEngineer ? Icons.engineering : Icons.local_hospital,
                                  color: isEngineer ? Colors.blue : Colors.red),
                            ),
                            if (isSuspended)
                              Positioned(bottom: 0, right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: const BoxDecoration(color: Colors.orange, shape: BoxShape.circle),
                                  child: const Icon(Icons.pause, size: 10, color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                        title: Text(name, style: TextStyle(fontWeight: FontWeight.bold, color: isSuspended ? Colors.grey : const Color(0xFF1E3A8A)), textAlign: TextAlign.right),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(isEngineer ? "مهندس - ${data['specialization'] ?? ''}" : "مستشفى - ${data['address'] ?? ''}",
                                style: const TextStyle(fontSize: 12), textAlign: TextAlign.right),
                            if (isEngineer && additionalSkills.isNotEmpty)
                              Text("خدمات إضافية: ${additionalSkills.join('، ')}", style: TextStyle(fontSize: 11, color: Colors.grey[600]), textAlign: TextAlign.right),
                            if (isEngineer && rating > 0)
                              Text("التقييم: ${rating.toStringAsFixed(1)} ⭐", style: const TextStyle(fontSize: 12, color: Colors.orange), textAlign: TextAlign.right),
                            Text(data['email'] ?? '', style: TextStyle(fontSize: 11, color: Colors.grey[500]), textAlign: TextAlign.right),
                            if (isSuspended)
                              const Text("⚠️ موقوف", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 11)),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (val) {
                            if (val == 'toggle') _toggleStatus(context, doc.id, name, status);
                            if (val == 'delete') _deleteUser(context, doc.id, name);
                          },
                          itemBuilder: (c) => [
                            PopupMenuItem(value: 'toggle', child: Row(mainAxisAlignment: MainAxisAlignment.end,
                              children: [Text(isSuspended ? "إعادة تفعيل" : "تعليق الحساب"), const SizedBox(width: 8), Icon(isSuspended ? Icons.play_arrow : Icons.pause, color: Colors.orange)])),
                            const PopupMenuItem(value: 'delete', child: Row(mainAxisAlignment: MainAxisAlignment.end,
                              children: [Text("حذف نهائي", style: TextStyle(color: Colors.red)), SizedBox(width: 8), Icon(Icons.delete, color: Colors.red)])),
                          ],
                          icon: const Icon(Icons.more_vert),
                        ),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1E3A8A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? const Color(0xFF1E3A8A) : Colors.grey[300]!),
        ),
        child: Text(label, style: TextStyle(color: selected ? Colors.white : Colors.grey[700], fontWeight: FontWeight.w600, fontSize: 13)),
      ),
    );
  }

  Future<void> _startAdminChat(BuildContext context, String targetUserId, String targetUserName) async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final chatQuery = await FirebaseFirestore.instance.collection('chats')
          .where('admin_id', isEqualTo: currentUserId)
          .where('user_id', isEqualTo: targetUserId)
          .where('is_admin_chat', isEqualTo: true)
          .limit(1)
          .get();

      String chatId;
      if (chatQuery.docs.isEmpty) {
        final docRef = await FirebaseFirestore.instance.collection('chats').add({
          'admin_id': currentUserId,
          'user_id': targetUserId,
          'created_at': FieldValue.serverTimestamp(),
          'last_message': 'بدء التواصل',
          'last_message_at': FieldValue.serverTimestamp(),
          'is_admin_chat': true,
        });
        chatId = docRef.id;
      } else {
        chatId = chatQuery.docs.first.id;
      }

      if (context.mounted) Navigator.pop(context); // Close loading
      if (context.mounted) {
        Navigator.push(context, MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherPartyName: targetUserName,
            deviceName: 'تواصل إداري',
          ),
        ));
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context); // Close loading
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e", textAlign: TextAlign.right), backgroundColor: Colors.red));
      }
    }
  }

  void _showUserProfile(BuildContext context, String uid, Map<String, dynamic> data) {
    final isEngineer = data['role'] == 'engineer';
    final name = data['full_name'] ?? data['hospital_name'] ?? 'بدون اسم';
    final imageBase64 = data['profile_image_base64'] as String?;
    final phone = data['phone'] ?? 'غير متاح';
    final email = data['email'] ?? 'غير متاح';
    final city = data['city'] ?? 'غير محدد';
    
    // Engineer specifics
    final specialization = data['specialization'] ?? 'غير محدد';
    final rating = data['rating'] != null ? (data['rating'] is int ? (data['rating'] as int).toDouble() : data['rating']) : 0.0;
    final additionalSkills = (data['additional_skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        builder: (_, scrollCtrl) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Scrollable content
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 12, bottom: 8),
                        width: 40, height: 4,
                        decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isEngineer ? [const Color(0xFF1E3A8A), const Color(0xFF1E1B4B)] : [const Color(0xFFB91C1C), const Color(0xFF7F1D1D)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                            ),
                            child: CircleAvatar(
                              radius: 38,
                              backgroundColor: isEngineer ? const Color(0xFF5D8BF4) : Colors.red[300],
                              backgroundImage: imageBase64 != null ? MemoryImage(base64Decode(imageBase64)) : null,
                              child: imageBase64 == null
                                  ? Icon(isEngineer ? Icons.engineering : Icons.local_hospital, size: 40, color: Colors.white)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(isEngineer ? "م. $name" : name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                                const SizedBox(height: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(isEngineer ? specialization : "مستشفى / عيادة", style: const TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                                if (isEngineer && additionalSkills.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: additionalSkills.map((s) => Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withOpacity(0.9),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(s, style: const TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.bold)),
                                      )).toList(),
                                    ),
                                  ),
                                if (isEngineer)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                                      Text(rating > 0 ? "${rating.toStringAsFixed(1)} / 5.0" : "لا يوجد تقييم",
                                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                                      const SizedBox(width: 5),
                                      const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                                    ]),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("معلومات التواصل", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E3A8A))),
                            const SizedBox(height: 12),
                            _infoTile(Icons.phone_rounded, "رقم الجوال", phone),
                            _infoTile(Icons.email_rounded, "البريد الإلكتروني", email),
                            _infoTile(Icons.location_city_rounded, "المدينة / المنطقة", city),
                            if (isEngineer) _infoTile(Icons.settings_suggest_rounded, "التخصص الفني", specialization),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
              // Fixed Button at bottom
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _startAdminChat(context, uid, name);
                    },
                    icon: const Icon(Icons.chat_rounded, color: Colors.white),
                    label: const Text('مراسلة المستخدم', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF5D8BF4), size: 20),
          const SizedBox(width: 8),
          Text("$label:", style: TextStyle(color: Colors.grey[500], fontSize: 12)),
          const SizedBox(width: 10),
          Expanded(child: Text(value, textAlign: TextAlign.left, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
        ],
      ),
    );
  }
}
