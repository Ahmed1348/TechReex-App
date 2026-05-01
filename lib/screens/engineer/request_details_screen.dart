import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import '../../services/notification_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class RequestDetailsScreen extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const RequestDetailsScreen({super.key, required this.requestId, required this.requestData});

  @override
  State<RequestDetailsScreen> createState() => _RequestDetailsScreenState();
}

class _RequestDetailsScreenState extends State<RequestDetailsScreen> {
  // حقول النموذج الجديدة
  final _diagnosisController    = TextEditingController(); // التشخيص
  final _serviceDescController  = TextEditingController(); // وصف الخدمة
  final _costController         = TextEditingController(); // التكلفة
  final _daysController         = TextEditingController(); // الأيام التقديرية

  String _selectedCurrency = 'SAR';
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isLoading = false;

  final List<String> _currencies = ['SAR', 'USD', 'AED', 'EUR'];

  @override
  void dispose() {
    _diagnosisController.dispose();
    _serviceDescController.dispose();
    _costController.dispose();
    _daysController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context, bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isStart) _startDate = picked;
        else _endDate = picked;
      });
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _submitOffer() async {
    if (_diagnosisController.text.trim().isEmpty || _serviceDescController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("يرجى ملء حقلَي التشخيص ووصف الخدمة على الأقل", textAlign: TextAlign.right), backgroundColor: Colors.orange),
      );
      return;
    }

    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("الرجاء الاتصال بالإنترنت لإتمام هذه العملية", textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
      return;
    }

    // بناء نص العرض المركّب لحفظه
    final offerText = [
      'التشخيص: ${_diagnosisController.text.trim()}',
      'وصف الخدمة: ${_serviceDescController.text.trim()}',
      if (_costController.text.trim().isNotEmpty) 'التكلفة: ${_costController.text.trim()} $_selectedCurrency',
      if (_daysController.text.trim().isNotEmpty) 'مدة الإنجاز: ${_daysController.text.trim()} أيام',
      if (_startDate != null) 'تاريخ البدء: ${_formatDate(_startDate)}',
      if (_endDate != null) 'تاريخ الانتهاء: ${_formatDate(_endDate)}',
    ].join('\n');

    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final engineerName = userDoc.data()?['full_name'] ?? 'مهندس';

      await FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .collection('offers')
          .doc(uid)
          .set({
        'engineer_id': uid,
        'engineer_name': engineerName,
        'offer_text': offerText,
        'diagnosis': _diagnosisController.text.trim(),
        'service_description': _serviceDescController.text.trim(),
        'estimated_cost': _costController.text.trim().isEmpty ? null : double.tryParse(_costController.text.trim()),
        'currency': _selectedCurrency,
        'estimated_days': _daysController.text.trim().isEmpty ? null : int.tryParse(_daysController.text.trim()),
        'start_date': _startDate?.toIso8601String(),
        'end_date': _endDate?.toIso8601String(),
        'created_at': FieldValue.serverTimestamp(),
      });

      // مسار تحديث الحقل has_offers في الطلب الرئيسي
      await FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .update({'has_offers': true});

      // إرسال إشعار للمستشفى أن هناك عرض جديد
      final hospitalId = widget.requestData['hospital_id'];
      if (hospitalId != null) {
        await NotificationService.sendNotification(
          targetUserId: hospitalId,
          title: "عرض صيانة جديد",
          body: "قام المهندس $engineerName بتقديم عرض على طلبك لصيانة ${widget.requestData['device_name']}",
          requestId: widget.requestId,
        );
      }

      if (mounted) {
        _diagnosisController.clear();
        _serviceDescController.clear();
        _costController.clear();
        _daysController.clear();
        setState(() { _startDate = null; _endDate = null; });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ تم تقديم عرضك الفني بنجاح، بانتظار موافقة المستشفى", textAlign: TextAlign.right),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("خطأ: ${e.toString()}", textAlign: TextAlign.right),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.requestData;
    final hospitalName = data['hospital_name'] ?? '';
    final deviceName = data['device_name'] ?? '';
    final description = data['description'] ?? 'لا يوجد وصف';
    final status = data['status'] ?? 'open';

    return Scaffold(
      appBar: AppBar(
        title: const Text("تفاصيل الطلب", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // فاخر: شعار المستشفى مع الاسم
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (data['hospital_logo_url'] != null) ...[
                    Hero(
                      tag: 'hospital_logo_${widget.requestId}',
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: Colors.transparent,
                        backgroundImage: CachedNetworkImageProvider(data['hospital_logo_url']),
                      ),
                    ),
                    const SizedBox(width: 15),
                  ] else ...[
                    const CircleAvatar(
                      radius: 25,
                      backgroundColor: Color(0xFF2563EB),
                      child: Icon(Icons.local_hospital, color: Colors.white),
                    ),
                    const SizedBox(width: 15),
                  ],
                  Expanded(
                    child: Text(
                      hospitalName.isEmpty ? "مستشفى غير محدد" : hospitalName, 
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
                const SizedBox(height: 20),

                // الصور المرفقة (عطل أو جهاز)
                if (data['fault_image_url'] != null || data['fault_image_base64'] != null || data['device_image_url'] != null || data['device_image_base64'] != null) ...[
                  const Text("الصور المرفقة:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 160,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        if (data['fault_image_url'] != null || data['fault_image_base64'] != null)
                          _buildPremiumGalleryImage(data['fault_image_url'], data['fault_image_base64'], "صورة العطل المرفقة"),
                        if (data['device_image_url'] != null || data['device_image_base64'] != null)
                          _buildPremiumGalleryImage(data['device_image_url'], data['device_image_base64'], "صورة الجهاز الأساسية"),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                ],

                // بطاقة معلومات الطلب
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.black.withOpacity(0.03)),
                    boxShadow: [BoxShadow(color: const Color(0x0A000000), blurRadius: 30, offset: const Offset(0, 10))],
                  ),
                  child: Column(
                    children: [
                      _buildRow("الجهاز", deviceName.isEmpty ? "غير محدد" : deviceName, Icons.biotech),
                      const Divider(),
                      _buildRow("نوع العطل", data['fault_type'] ?? 'غير محدد', Icons.build),
                      const Divider(),
                      _buildRow("الأولوية", data['priority'] ?? 'غير محدد', Icons.priority_high, iconColor: data['priority'] == 'عالية' ? Colors.red : (data['priority'] == 'متوسطة' ? Colors.orange : Colors.green)),
                      const Divider(),
                      _buildRow("الحالة الحالية", _statusText(status), Icons.info_outline,
                          iconColor: _statusColor(status)),
                    ],
                  ),
                ),
                const SizedBox(height: 25),
                const Text("وصف العطل الفني:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(15),
                  width: double.infinity,
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.grey[200]!), borderRadius: BorderRadius.circular(15), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 6)]),
                  child: Text(description, textAlign: TextAlign.right, style: const TextStyle(height: 1.6, fontSize: 15)),
                ),

                if (status == 'open') ...[
                  const SizedBox(height: 30),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text("✨ تقديم عرضك الفني", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1E3A8A))),
                  const SizedBox(height: 4),
                  Text("املأ التفاصيل وسيتم إرسال عرضك للمستشفى", style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                  const SizedBox(height: 20),

                  TextField(
                    controller: _diagnosisController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'التشخيص',
                      prefixIcon: const Icon(Icons.medical_services_outlined, color: Color(0xFF1E3A8A)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: _serviceDescController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'وصف الخدمة',
                      prefixIcon: const Icon(Icons.description_outlined, color: Color(0xFF1E3A8A)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      // dropdown العملة
                      SizedBox(
                        width: 110,
                        child: DropdownButtonFormField<String>(
                          value: _selectedCurrency,
                          items: _currencies.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                          onChanged: (val) => setState(() => _selectedCurrency = val!),
                          decoration: InputDecoration(
                            labelText: 'العملة',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // حقل التكلفة
                      Expanded(
                        child: TextField(
                          controller: _costController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'التكلفة التقديرية',
                            prefixIcon: const Icon(Icons.attach_money_rounded, color: Color(0xFF1E3A8A)),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            filled: true,
                            fillColor: Colors.grey[50],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: _daysController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'الأيام التقديرية (اختياري)',
                      prefixIcon: const Icon(Icons.calendar_month_rounded, color: Color(0xFF1E3A8A)),
                      hintText: 'عدد الأيام المتوقعة للإنجاز',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 5. تاريخ البدء والانتهاء
                  Row(
                    children: [
                      // تاريخ البدء
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(context, true),
                          icon: const Icon(Icons.play_circle_outline, size: 18),
                          label: Text(
                            _startDate == null ? 'تاريخ البدء' : _formatDate(_startDate),
                            style: TextStyle(fontSize: 13, color: _startDate == null ? Colors.grey : const Color(0xFF1E3A8A)),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Colors.grey),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // تاريخ الانتهاء
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(context, false),
                          icon: const Icon(Icons.stop_circle_outlined, size: 18),
                          label: Text(
                            _endDate == null ? 'تاريخ الانتهاء' : _formatDate(_endDate),
                            style: TextStyle(fontSize: 13, color: _endDate == null ? Colors.grey : const Color(0xFF1E3A8A)),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(color: Colors.grey),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 25),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ElevatedButton.icon(
                          onPressed: _submitOffer,
                          icon: const Icon(Icons.send_rounded, color: Colors.white),
                          label: const Text("إرسال العرض للمستشفى", style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                  ),
                ] else ...[
                  const SizedBox(height: 30),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.orange[200]!)),
                    child: Column(
                      children: [
                        Icon(Icons.lock_clock, color: Colors.orange[700], size: 35),
                        const SizedBox(height: 8),
                        Text("هذا الطلب ${_statusText(status)} ولم يعد يقبل عروضاً جديدة.", textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange[800])),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
    );
  }

  String _statusText(String status) {
    switch (status) {
      case 'open': return 'مفتوح';
      case 'in_progress': return 'قيد الإصلاح';
      case 'awaiting_parts': return 'بانتظار قطع الغيار';
      case 'completed': return 'مكتمل';
      default: return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'open': return Colors.blue;
      case 'in_progress': return Colors.orange;
      case 'completed': return Colors.green;
      default: return Colors.grey;
    }
  }

  Widget _buildRow(String label, String value, IconData icon, {Color iconColor = const Color(0xFF1E3A8A)}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.grey)),
          ],
        ),
        Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
      ],
    );
  }

  Widget _buildPremiumGalleryImage(String? url, String? base64Str, String label) {
    return Container(
      width: 140,
      margin: const EdgeInsetsDirectional.only(end: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 10)],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(15),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: base64Str != null 
                  ? Image.memory(base64Decode(base64Str), fit: BoxFit.contain)
                  : CachedNetworkImage(
                      imageUrl: url ?? '',
                      fit: BoxFit.contain,
                      errorWidget: (context, url, err) => const Icon(Icons.broken_image, color: Colors.grey),
                    ),
            ),
          ),
          Positioned(
            bottom: 0, left: 0, right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter, end: Alignment.topCenter,
                  colors: [Colors.black.withOpacity(0.8), Colors.transparent],
                ),
                borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(15), bottomRight: Radius.circular(15)),
              ),
              child: Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }
}