import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class InternalRequestDetails extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const InternalRequestDetails({super.key, required this.requestId, required this.requestData});

  @override
  State<InternalRequestDetails> createState() => _InternalRequestDetailsState();
}

class _InternalRequestDetailsState extends State<InternalRequestDetails> {
  bool _isLoading = false;

  Future<void> _updateStatus(String newStatus) async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("الرجاء الاتصال بالإنترنت لإستكمال العملية", textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
      return;
    }
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
        'status': newStatus,
      });

      if (newStatus == 'completed') {
        try {
          final deviceQuery = await FirebaseFirestore.instance
              .collection('devices')
              .where('hospital_id', isEqualTo: widget.requestData['hospital_id'])
              .where('name', isEqualTo: widget.requestData['device_name'])
              .get();
          for (var doc in deviceQuery.docs) {
            await doc.reference.update({'status': 'working'});
          }
        } catch(_) {}
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تحديث حالة الطلب بنجاح"), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _escalateToManager() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("الرجاء الاتصال بالإنترنت لإستكمال العملية", textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
      return;
    }
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
        'request_type': 'Pending_Admin',
        'status': 'open',
        'assigned_engineer_id': null,
        'assigned_engineer_name': null,
        'escalated_message': 'المهندس الداخلي أفاد بأن العطل يحتاج لدعم خارجي أو معقد جداً',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تصعيد الطلب للمدير بنجاح"), backgroundColor: Colors.orange));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.requestData;
    final status = data['status'] ?? 'open';
    final mediaUrl = data['media_url'];

    return Scaffold(
      appBar: AppBar(
        title: const Text("تفاصيل الطلب الداخلي"),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("الجهاز: ${data['device_name']}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1E3A8A))),
                    const SizedBox(height: 5),
                    Text("القسم: ${data['device_department'] ?? 'غير محدد'}", style: TextStyle(color: Colors.grey[600])),
                    const SizedBox(height: 5),
                    Text("نوع العطل: ${data['fault_type'] ?? 'غير محدد'}", style: TextStyle(color: Colors.orange[800], fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text("الأولوية: ${data['priority'] ?? 'غير محدد'}", style: TextStyle(color: data['priority'] == 'عالية' ? Colors.red : (data['priority'] == 'متوسطة' ? Colors.orange : Colors.green))),
                    const Divider(height: 20, thickness: 1),
                    const Text("وصف العطل:", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text(data['description'] ?? 'لا يوجد وصف'),
                  ],
                ),
              ),

              if (mediaUrl != null) ...[
                const SizedBox(height: 20),
                const Text("المرفقات:", style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.grey[300]!),
                    image: DecorationImage(
                      image: CachedNetworkImageProvider(mediaUrl),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 40),

              if (status == 'open') ...[
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: _isLoading ? const Center(child: CircularProgressIndicator()) : ElevatedButton(
                    onPressed: () => _updateStatus('in_progress'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    child: const Text("بدء العمل (جاري التنفيذ)", style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 15),
              ] else if (status == 'in_progress') ...[
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: _isLoading ? const Center(child: CircularProgressIndicator()) : ElevatedButton(
                    onPressed: () => _updateStatus('completed'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    child: const Text("إنهاء العمل (تم الإصلاح)", style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 15),
              ],

              if (status != 'completed')
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: _isLoading ? const Center(child: CircularProgressIndicator()) : OutlinedButton(
                    onPressed: _escalateToManager,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                    ),
                    child: const Text("تصعيد لمدير المستشفى (يحتاج فريق خارجي)", style: TextStyle(fontSize: 14)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
