import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class AdminReviewEngineerScreen extends StatefulWidget {
  final String uid;
  final String name;

  const AdminReviewEngineerScreen({super.key, required this.uid, required this.name});

  @override
  State<AdminReviewEngineerScreen> createState() => _AdminReviewEngineerScreenState();
}

class _AdminReviewEngineerScreenState extends State<AdminReviewEngineerScreen> {
  Future<void> _approveUser() async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(widget.uid).update({'status': 'active'});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم قبول المهندس وتفعيل حسابه بنجاح", textAlign: TextAlign.right), backgroundColor: Colors.green));
        Navigator.pop(context); // Go back to pending list
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _rejectSpecificDocument(String documentName, String statusFieldName) async {
    final TextEditingController reasonController = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text("سبب رفض $documentName", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red)),
        content: TextField(
          controller: reasonController,
          maxLines: 3,
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            hintText: "اكتب سبب الرفض بالتفصيل ليقوم المهندس بتصحيحه...",
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("الرجاء كتابة سبب الرفض", textAlign: TextAlign.right), backgroundColor: Colors.red));
                return;
              }
              Navigator.pop(c, true);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("تأكيد الرفض"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final reason = reasonController.text.trim();
      try {
        await FirebaseFirestore.instance.collection('users').doc(widget.uid).update({
          statusFieldName: 'rejected',
          '${statusFieldName}_reason': reason, // e.g. id_card_status_reason
          'status': 'rejected', // Mark overall status as rejected so user knows
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("تم رفض $documentName وإرسال الملاحظة للمهندس", textAlign: TextAlign.right), backgroundColor: Colors.red));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
        }
      }
    }
  }

  Future<void> _acceptSpecificDocument(String statusFieldName) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(widget.uid).update({
        statusFieldName: 'accepted',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم قبول الوثيقة", textAlign: TextAlign.right), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('مراجعة طلب: ${widget.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(widget.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || !snapshot.data!.exists) return const Center(child: Text("بيانات المستخدم غير موجودة"));
          
          final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          final identityInfo = data['identity_info'] as Map<String, dynamic>? ?? {};

          // Status checks
          final isIdAccepted = data['id_card_status'] == 'accepted';
          final isCertAccepted = data['cert_status'] == 'accepted';
          final isSelfieAccepted = data['selfie_status'] == 'accepted';
          
          final canApproveOverall = isIdAccepted && isCertAccepted && isSelfieAccepted;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _buildSectionTitle("البيانات الأساسية للمهندس", Icons.person),
              _buildInfoCard([
                _buildInfoRow("الاسم الأول", data['first_name']),
                _buildInfoRow("الاسم الثاني", data['second_name']),
                _buildInfoRow("الاسم الثالث", data['third_name']),
                _buildInfoRow("اللقب", data['last_name']),
                _buildInfoRow("الاسم الرباعي (القديم)", data['full_name']),
                const Divider(),
                _buildInfoRow("رقم الهاتف", data['phone']),
                _buildInfoRow("البريد الإلكتروني", data['email']),
                _buildInfoRow("التخصص والخبرات", data['specialization']),
              ]),

              const SizedBox(height: 25),
              _buildSectionTitle("بيانات الهوية والإقامة", Icons.badge),
              if (identityInfo.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text("لم يقم المهندس بتعبئة بيانات الهوية بعد.", textAlign: TextAlign.right, style: TextStyle(color: Colors.red)),
                )
              else
                _buildInfoCard([
                  _buildInfoRow("نوع الهوية", identityInfo['id_type']),
                  _buildInfoRow("رقم الهوية", identityInfo['id_number']),
                  _buildInfoRow("الجنسية", identityInfo['nationality']),
                  _buildInfoRow("تاريخ الإصدار", identityInfo['issue_date']),
                  _buildInfoRow("تاريخ الانتهاء", identityInfo['expiry_date']),
                  _buildInfoRow("جهة الإصدار", identityInfo['issue_place']),
                  _buildInfoRow("مكان الميلاد", identityInfo['birth_place']),
                  _buildInfoRow("تاريخ الميلاد", identityInfo['birth_date']),
                  const Divider(),
                  _buildInfoRow("الدولة", identityInfo['country']),
                  _buildInfoRow("المدينة", identityInfo['city']),
                  _buildInfoRow("المديرية", identityInfo['district']),
                  _buildInfoRow("المنطقة", identityInfo['area']),
                  _buildInfoRow("العنوان التفصيلي", identityInfo['address']),
                ]),

              const SizedBox(height: 30),
              _buildSectionTitle("مراجعة الوثائق المرفقة", Icons.photo_library),
              const SizedBox(height: 10),
              
              // البطاقة الشخصية (أمامية وخلفية معاً يمثلان وثيقة واحدة)
              _buildDocumentReviewCard(
                title: "صورة الهوية الوطنية",
                base64Front: data['id_card_front_base64'] ?? data['id_card_base64'], // fallback to old
                base64Back: data['id_card_back_base64'],
                status: data['id_card_status'],
                rejectReason: data['id_card_status_reason'],
                statusFieldName: 'id_card_status',
              ),
              
              // السيلفي
              _buildDocumentReviewCard(
                title: "صورة السيلفي مع الهوية",
                base64Front: data['selfie_id_base64'],
                status: data['selfie_status'],
                rejectReason: data['selfie_status_reason'],
                statusFieldName: 'selfie_status',
              ),
              
              // الشهادة
              _buildDocumentReviewCard(
                title: "صورة الشهادة الجامعية",
                base64Front: data['cert_base64'],
                status: data['cert_status'],
                rejectReason: data['cert_status_reason'],
                statusFieldName: 'cert_status',
              ),

              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: canApproveOverall ? _approveUser : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  disabledBackgroundColor: Colors.grey[400],
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
                ),
                child: Text(
                  canApproveOverall ? 'اعتماد وتفعيل حساب المهندس' : 'يجب قبول جميع الوثائق أولاً (3/3)',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)
                ),
              ),
              const SizedBox(height: 30),
            ],
          );
        }
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
          const SizedBox(width: 8),
          Icon(icon, color: const Color(0xFF1E3A8A)),
        ],
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildInfoRow(String label, dynamic value) {
    if (value == null || value.toString().trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text("$label:", style: const TextStyle(color: Colors.grey, fontSize: 13)),
          const SizedBox(width: 15),
          Expanded(child: Text(value.toString(), textAlign: TextAlign.right, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  Widget _buildDocumentReviewCard({
    required String title,
    String? base64Front,
    String? base64Back,
    String? status,
    String? rejectReason,
    required String statusFieldName,
  }) {
    if (base64Front == null && base64Back == null) {
      return Card(
        margin: const EdgeInsets.only(bottom: 20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text("لم يقم المهندس برفع $title بعد", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red)),
        ),
      );
    }

    final isAccepted = status == 'accepted';
    final isRejected = status == 'rejected';

    return Container(
      margin: const EdgeInsets.only(bottom: 25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isAccepted ? Colors.green : (isRejected ? Colors.red : Colors.grey[300]!),
          width: 2
        ),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            decoration: BoxDecoration(
              color: isAccepted ? Colors.green.withOpacity(0.1) : (isRejected ? Colors.red.withOpacity(0.1) : Colors.grey[100]),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (isAccepted)
                  const Row(children: [Text("مقبولة", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)), SizedBox(width: 5), Icon(Icons.check_circle, color: Colors.green, size: 20)])
                else if (isRejected)
                  const Row(children: [Text("مرفوضة", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)), SizedBox(width: 5), Icon(Icons.cancel, color: Colors.red, size: 20)])
                else
                  const Row(children: [Text("قيد المراجعة", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)), SizedBox(width: 5), Icon(Icons.hourglass_top, color: Colors.orange, size: 20)]),
                
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
          ),
          
          // Images
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                if (base64Back != null)
                  Expanded(
                    child: Column(
                      children: [
                        const Text("الخلفية", style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 5),
                        _buildImage(base64Back),
                      ],
                    ),
                  ),
                if (base64Back != null && base64Front != null) const SizedBox(width: 10),
                if (base64Front != null)
                  Expanded(
                    child: Column(
                      children: [
                        if (base64Back != null) const Text("الأمامية", style: TextStyle(color: Colors.grey)),
                        if (base64Back != null) const SizedBox(height: 5),
                        _buildImage(base64Front),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          if (isRejected && rejectReason != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Text("سبب الرفض المرسل: $rejectReason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold)),
            ),

          // Actions
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _rejectSpecificDocument(title, statusFieldName),
                    icon: const Icon(Icons.close, color: Colors.red, size: 18),
                    label: const Text('رفض', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isAccepted ? null : () => _acceptSpecificDocument(statusFieldName),
                    icon: Icon(isAccepted ? Icons.check_circle : Icons.check, color: Colors.white, size: 18),
                    label: Text(isAccepted ? 'تم القبول' : 'قبول', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isAccepted ? Colors.green : const Color(0xFF5D8BF4),
                      disabledBackgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage(String base64Str) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: InteractiveViewer(
        child: Image.memory(
          base64Decode(base64Str),
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Center(child: Text("خطأ في عرض الصورة")),
        ),
      ),
    );
  }
}
