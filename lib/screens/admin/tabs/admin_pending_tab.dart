import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import '../admin_review_engineer_screen.dart';
import '../admin_review_hospital_screen.dart';
import '../../../services/sms_service.dart';

class AdminPendingTab extends StatefulWidget {
  const AdminPendingTab({super.key});

  @override
  State<AdminPendingTab> createState() => _AdminPendingTabState();
}

class _AdminPendingTabState extends State<AdminPendingTab> {
  late Stream<QuerySnapshot> _pendingStream;

  @override
  void initState() {
    super.initState();
    _pendingStream = FirebaseFirestore.instance.collection('users').where('status', whereIn: ['pending', 'rejected']).snapshots();
  }

  Future<void> _approveUser(BuildContext context, String uid, Map<String, dynamic> data) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({'status': 'active'});
      
      // إرسال رسالة نصية لتأكيد التفعيل
      if (data.containsKey('phone')) {
        await SmsService.sendSms(
          targetPhone: data['phone'],
          message: "مرحباً بك في TechReex! تم توثيق وتفعيل حسابك بنجاح. يمكنك الآن الدخول لتطبيقنا والاستفادة من الخدمات.",
        );
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم قبول المستخدم بنجاح", textAlign: TextAlign.right), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _rejectUser(BuildContext context, String uid, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("تأكيد الرفض", textAlign: TextAlign.right),
        content: Text("هل تريد رفض وحذف طلب تسجيل: $name؟", textAlign: TextAlign.right),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("نعم، رفض"),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم رفض الطلب وحذفه", textAlign: TextAlign.right), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: _pendingStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 80, color: Colors.green[200]),
                const SizedBox(height: 15),
                const Text("لا توجد طلبات تسجيل معلقة", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                Text("جميع الطلبات تمت مراجعتها", style: TextStyle(color: Colors.grey[500])),
              ],
            ),
          );
        }

        final users = snapshot.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(15),
          itemCount: users.length,
          itemBuilder: (context, index) {
            final doc = users[index];
            final data = doc.data() as Map<String, dynamic>;
            final isEngineer = data['role'] == 'engineer';
            final name = data['full_name'] ?? data['hospital_name'] ?? 'بدون اسم';

            return Container(
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4))],
                border: Border(right: BorderSide(color: isEngineer ? Colors.blue : Colors.red, width: 4)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: (isEngineer ? Colors.blue : Colors.red).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(isEngineer ? "مهندس" : "مستشفى",
                              style: TextStyle(color: isEngineer ? Colors.blue : Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF1E3A8A))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (isEngineer) ...[
                      _infoRow(Icons.biotech_outlined, "التخصص الأساسي", data['specialization'] ?? '-'),
                      if ((data['additional_skills'] as List<dynamic>?)?.isNotEmpty == true)
                        _infoRow(Icons.add_task_rounded, "خدمات إضافية", (data['additional_skills'] as List<dynamic>).join('، ')),
                      _infoRow(Icons.phone_outlined, "الهاتف", data['phone'] ?? '-'),
                      _infoRow(Icons.email_outlined, "البريد", data['email'] ?? '-'),
                    ] else ...[
                      _infoRow(Icons.location_on_outlined, "العنوان", data['address'] ?? '-'),
                      _infoRow(Icons.phone_outlined, "هاتف الاستقبال", data['phone'] ?? '-'),
                      _infoRow(Icons.email_outlined, "البريد", data['email'] ?? '-'),
                    ],
                    const SizedBox(height: 15),
                    if (isEngineer) ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _showEngineerDetails(context, doc.id, name),
                          icon: const Icon(Icons.document_scanner_rounded, size: 18, color: Colors.white),
                          label: const Text("مراجعة الطلب والوثائق", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 12)
                          ),
                        ),
                      ),
                    ] else ...[
                      // Hospital Review Button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _showHospitalDetails(context, doc.id, name, data),
                          icon: const Icon(Icons.document_scanner_rounded, size: 18),
                          label: const Text("مراجعة بيانات المنشأة والمسؤول", style: TextStyle(fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _rejectUser(context, doc.id, name),
                              icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 18),
                              label: const Text("رفض", style: TextStyle(color: Colors.red)),
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: () => _approveUser(context, doc.id, data),
                              icon: const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
                              label: const Text("قبول وتفعيل الحساب", style: TextStyle(color: Colors.white)),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF5D8BF4)),
          const SizedBox(width: 5),
          Text("$label:", style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(width: 5),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: TextStyle(color: Colors.grey[700], fontSize: 13))),
        ],
      ),
    );
  }

  void _showEngineerDetails(BuildContext context, String uid, String name) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AdminReviewEngineerScreen(uid: uid, name: name)),
    );
  }

  void _showHospitalDetails(BuildContext context, String uid, String name, Map<String, dynamic> data) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AdminReviewHospitalScreen(uid: uid, name: name)),
    );
  }
}
