import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RequestRoutingDialog extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const RequestRoutingDialog({super.key, required this.requestId, required this.requestData});

  @override
  State<RequestRoutingDialog> createState() => _RequestRoutingDialogState();
}

class _RequestRoutingDialogState extends State<RequestRoutingDialog> {
  bool _isLoading = false;
  String? _selectedEngineerId;
  String? _selectedEngineerName;

  Future<void> _routeInternally() async {
    if (_selectedEngineerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("يرجى اختيار مهندس داخلي")));
      return;
    }
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
        'request_type': 'Internal_Routing',
        'assigned_engineer_id': _selectedEngineerId,
        'assigned_engineer_name': _selectedEngineerName,
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تحويل الطلب داخلياً بنجاح", textAlign: TextAlign.right), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _routeExternally() async {
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
        'request_type': 'Public_Market',
        // Optional: clear any internal engineer if it was sent back
        'assigned_engineer_id': null,
        'assigned_engineer_name': null,
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم نشر الطلب للمهندسين المستقلين بنجاح", textAlign: TextAlign.right), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("فرز وتوجيه الطلب", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
            const SizedBox(height: 10),
            Text("الجهاز: ${widget.requestData['device_name']}", style: const TextStyle(fontWeight: FontWeight.bold)),
            Text("المشكلة: ${widget.requestData['description']}", style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 20),

            const Text("الخيار الأول: تحويل لمهندس داخلي", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('parent_hospital_id', isEqualTo: uid)
                  .where('role', isEqualTo: 'internal_engineer')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Text("لا يوجد مهندسين داخليين مسجلين", style: TextStyle(color: Colors.red));
                }
                
                final engineers = snapshot.data!.docs;
                return DropdownButtonFormField<String>(
                  value: _selectedEngineerId,
                  hint: const Text("اختر مهندس من القسم"),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                  ),
                  items: engineers.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return DropdownMenuItem<String>(
                      value: doc.id,
                      child: Text(data['full_name'] ?? 'مهندس مجهول'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedEngineerId = val;
                      final selectedDoc = engineers.firstWhere((element) => element.id == val);
                      final d = selectedDoc.data() as Map<String, dynamic>;
                      _selectedEngineerName = d['full_name'];
                    });
                  },
                );
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _routeInternally,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text("تأكيد التحويل الداخلي", style: TextStyle(color: Colors.white)),
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Divider(thickness: 2),
            ),

            const Text("الخيار الثاني: نشر الطلب للسوق الخارجي", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _routeExternally,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text("نشر للمهندسين المستقلين", style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
