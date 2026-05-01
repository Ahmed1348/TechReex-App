import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';

class EngineerCertificatesScreen extends StatefulWidget {
  const EngineerCertificatesScreen({super.key});

  @override
  State<EngineerCertificatesScreen> createState() => _EngineerCertificatesScreenState();
}

class _EngineerCertificatesScreenState extends State<EngineerCertificatesScreen> {
  bool _isUploading = false;

  Future<void> _uploadRequiredDoc(String fieldName, String title, String statusFieldName) async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
      if (result == null || result.files.single.bytes == null) return;
      
      setState(() => _isUploading = true);
      final bytes = result.files.single.bytes!;
      final base64Image = base64Encode(bytes);
      final uid = FirebaseAuth.instance.currentUser!.uid;

      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        fieldName: base64Image,
        statusFieldName: 'pending',
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم رفع $title بنجاح!', textAlign: TextAlign.right), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e', textAlign: TextAlign.right), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Widget _buildRequiredDocCard(String title, bool isUploaded, String fieldName, String statusFieldName, String? docStatus) {
    bool isAccepted = docStatus == 'accepted';
    bool isRejected = docStatus == 'rejected';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(10), 
        border: Border.all(
          color: isAccepted ? Colors.green : (isRejected ? Colors.red : Colors.grey[300]!)
        )
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (isAccepted)
            const Text("مقبولة", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
          else if (isRejected)
            TextButton.icon(
              onPressed: () => _uploadRequiredDoc(fieldName, title, statusFieldName),
              icon: const Icon(Icons.upload_rounded, color: Colors.red),
              label: const Text("تغيير الصورة", style: TextStyle(color: Colors.red)),
            )
          else
            TextButton(
              onPressed: () => _uploadRequiredDoc(fieldName, title, statusFieldName),
              child: Text(isUploaded ? "تغيير الصورة" : "رفع الصورة", style: const TextStyle(color: Color(0xFF5D8BF4))),
            ),
          Row(
            children: [
              if (isAccepted)
                const Icon(Icons.check_circle, color: Colors.green, size: 20)
              else if (isRejected)
                const Icon(Icons.cancel, color: Colors.red, size: 20)
              else if (isUploaded)
                const Icon(Icons.hourglass_top_rounded, color: Colors.orange, size: 20)
              else
                const Icon(Icons.error_outline, color: Colors.grey, size: 20),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('الوثائق الأساسية'),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, userSnap) {
          if (userSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final userData = userSnap.data?.data() as Map<String, dynamic>?;
          final status = userData?['status'] ?? '';
          
          final idCard = userData?['id_card_base64'];
          final cert = userData?['cert_base64'];
          final selfie = userData?['selfie_id_base64'];

          final idCardStatus = userData?['id_card_status'];
          final certStatus = userData?['cert_status'];
          final selfieStatus = userData?['selfie_status'];

          final bool isAllUploaded = idCard != null && cert != null && selfie != null;

          return SingleChildScrollView(
            child: Column(
              children: [
                if (status == 'pending')
                  Container(
                    width: double.infinity,
                    color: Colors.blue[50],
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.hourglass_top_rounded, size: 50, color: Colors.blue),
                        const SizedBox(height: 10),
                        const Text(
                          "طلبك قيد المراجعة",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ],
                    ),
                  ),
                Container(
                  color: status == 'rejected' ? Colors.red[50] : Colors.white,
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (status == 'rejected')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 15),
                          child: Text(
                            "تم الرفض: ${userData?['rejection_reason'] ?? 'يرجى مراجعة الوثائق المرفوضة وإعادة رفعها'}",
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 14),
                          ),
                        ),
                      Text(
                        "الوثائق المطلوبة لحسابك:",
                        textAlign: TextAlign.right,
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[800], fontSize: 16),
                      ),
                      const SizedBox(height: 15),
                      _buildRequiredDocCard("صورة البطاقة الشخصية", idCard != null, 'id_card_base64', 'id_card_status', idCardStatus),
                      _buildRequiredDocCard("صورة الشهادة الجامعية", cert != null, 'cert_base64', 'cert_status', certStatus),
                      _buildRequiredDocCard("صورة شخصية مع البطاقة", selfie != null, 'selfie_id_base64', 'selfie_status', selfieStatus),
                      
                      if ((status == 'incomplete' || status == 'rejected') && isAllUploaded) ...[
                        const SizedBox(height: 20),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                          ),
                          onPressed: () async {
                            setState(() => _isUploading = true);
                            await FirebaseFirestore.instance.collection('users').doc(uid).update({'status': 'pending'});
                            setState(() => _isUploading = false);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم إرسال الطلب للمراجعة!', textAlign: TextAlign.right), backgroundColor: Colors.green));
                            }
                          },
                          child: _isUploading 
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Text("إرسال الوثائق للمراجعة وتفعيل الحساب", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                      ]
                    ],
                  ),
                ),
              ],
            ),
          );
        }
      ),
    );
  }
}
