import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';

class DeviceDetailsScreen extends StatelessWidget {
  final String deviceName;
  final String deviceId;

  const DeviceDetailsScreen({
    super.key,
    required this.deviceName,
    required this.deviceId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("تفاصيل الجهاز"),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('devices').doc(deviceId).get(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snap.hasData && snap.data!.exists
              ? snap.data!.data() as Map<String, dynamic>
              : <String, dynamic>{};

          final status = data['status'] ?? 'working';
          
          String statusText = status;
          if (status == 'working') statusText = 'يعمل بشكل طبيعي';
          if (status == 'faulty') statusText = 'خارج الخدمة';

          final statusColor = (statusText == 'يعمل بشكل طبيعي' || statusText == 'يعمل') 
              ? Colors.green 
              : (statusText == 'خارج الخدمة' || statusText == 'معطل') ? Colors.red : Colors.orange;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: (data['image_base64'] != null)
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(50),
                            child: Image.memory(
                              base64Decode(data['image_base64']),
                              width: 90,
                              height: 90,
                              fit: BoxFit.cover,
                            ),
                          )
                        : (data['image_url'] != null)
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(50),
                                child: Image.network(
                                  data['image_url'],
                                  width: 90,
                                  height: 90,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : CircleAvatar(
                                radius: 45,
                                backgroundColor: const Color(0xFF1E3A8A).withOpacity(0.1),
                                child: const Icon(Icons.biotech, size: 50, color: Color(0xFF1E3A8A)),
                              ),
                  ),
                  const SizedBox(height: 20),

                  const Text("المعلومات العامة", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow("اسم الجهاز", data['name'] ?? deviceName),
                        const Divider(),
                        _buildInfoRow("التصنيف", data['category']?.isNotEmpty == true ? data['category'] : 'غير مدخل'),
                        const Divider(),
                        _buildInfoRow("القسم", data['department'] ?? 'غير محدد'),
                        const Divider(),
                        _buildInfoRow("الموقع", data['location']?.isNotEmpty == true ? data['location'] : 'غير مدخل'),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text("الحالة التشغيلية :", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                              child: Text(statusText, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  const Text("معلومات الشركة المصنعة", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow("الشركة المصنعة", data['manufacturer']?.isNotEmpty == true ? data['manufacturer'] : 'غير مدخل'),
                        const Divider(),
                        _buildInfoRow("الموديل", data['model']?.isNotEmpty == true ? data['model'] : 'غير مدخل'),
                        const Divider(),
                        _buildInfoRow("الرقم التسلسلي", data['serial_number']?.isNotEmpty == true ? data['serial_number'] : 'غير مدخل'),
                        const Divider(),
                        _buildInfoRow("سنة الصنع", data['manufacture_year']?.isNotEmpty == true ? data['manufacture_year'].toString() : 'غير مدخل'),
                      ],
                    ),
                  ),

                const SizedBox(height: 25),
                const Text("سجل طلبات الصيانة", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1E3A8A))),
                const SizedBox(height: 10),

                // سجل طلبات الصيانة لهذا الجهاز من Firestore
                // ملاحظة: تم إزالة orderBy من الـ query لتجنب الحاجة لـ Composite Index
                // الترتيب يتم محلياً في الكود بعد استلام البيانات
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('maintenance_requests')
                      .where('device_name', isEqualTo: data['name'] ?? deviceName)
                      .limit(10)
                      .snapshots(),
                  builder: (context, reqSnap) {
                    // إذا كان هناك خطأ أظهر رسالة واضحة
                    if (reqSnap.hasError) {
                      return Text("تعذر تحميل السجل: ${reqSnap.error}", style: const TextStyle(color: Colors.red, fontSize: 12));
                    }
                    if (reqSnap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!reqSnap.hasData || reqSnap.data!.docs.isEmpty) {
                      return Text("لا يوجد سجل صيانة لهذا الجهاز بعد", style: TextStyle(color: Colors.grey[500]));
                    }

                    // ترتيب البيانات محلياً من الأحدث للأقدم
                    final docs = reqSnap.data!.docs.toList();
                    docs.sort((a, b) {
                      final aData = a.data() as Map<String, dynamic>;
                      final bData = b.data() as Map<String, dynamic>;
                      final aTime = aData['created_at'];
                      final bTime = bData['created_at'];
                      if (aTime == null && bTime == null) return 0;
                      if (aTime == null) return 1;
                      if (bTime == null) return -1;
                      return (bTime as dynamic).compareTo(aTime);
                    });
                    final latest = docs.take(5).toList();

                    return Column(
                      children: latest.map((doc) {
                        final d = doc.data() as Map<String, dynamic>;
                        final s = d['status'] ?? '';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          child: ListTile(
                            title: Text(d['description'] ?? '', textAlign: TextAlign.right, style: const TextStyle(fontSize: 14)),
                            subtitle: Text(
                              s == 'completed' ? 'مكتمل' : s == 'in_progress' ? 'قيد الإصلاح' : 'مفتوح',
                              textAlign: TextAlign.right,
                              style: TextStyle(color: s == 'completed' ? Colors.green : Colors.orange, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                            leading: Icon(
                              s == 'completed' ? Icons.check_circle : Icons.pending,
                              color: s == 'completed' ? Colors.green : Colors.orange,
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text("$title :", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
          Expanded(child: Text(value, textAlign: TextAlign.left, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }
}