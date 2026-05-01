import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import '../../services/notification_service.dart';
import '../../services/ai_service.dart';
import '../../services/sms_service.dart';

class CreateMaintenanceRequestScreen extends StatefulWidget {
  const CreateMaintenanceRequestScreen({super.key});

  @override
  State<CreateMaintenanceRequestScreen> createState() => _CreateMaintenanceRequestScreenState();
}

class _CreateMaintenanceRequestScreenState extends State<CreateMaintenanceRequestScreen> {
  // بيانات الجهاز المختار (نجلبها كاملة عند الاختيار لضمان دقة المطابقة)
  String? _selectedDeviceName;
  String? _selectedDeviceCategory;   // ← هذا هو الحقل المهم للمطابقة
  String? _selectedDeviceDepartment;
  String? _selectedDeviceImageUrl;
  String? _selectedDeviceImageBase64;
  Map<String, dynamic>? _selectedDeviceData; // لاستخدامها في الذكاء الاصطناعي

  final _faultTypeController = TextEditingController();
  String? _selectedPriority;
  final _descriptionController = TextEditingController();
  final _deviceNameController = TextEditingController(); // للإدخال اليدوي
  
  String _selectedServiceType = 'صيانة وإصلاح'; // الخدمة الافتراضية
  final List<String> _serviceTypes = [
    'صيانة وإصلاح',
    'فحص ومعايرة',
    'تركيب وتجهيز',
    'بيع أجهزة طبية',
  ];
  
  // صورة العطل
  Uint8List? _selectedFaultImageBytes;
  String? _selectedFaultImageName;
  
  bool _isLoading = false;
  bool _isAiLoading = false;

  Future<void> _pickFaultImage() async {
    final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
    if (result != null && result.files.isNotEmpty) {

      setState(() {
        _selectedFaultImageBytes = result.files.first.bytes;
        _selectedFaultImageName = result.files.first.name;
      });
    }
  }

  Future<void> _submitRequest() async {
    final deviceName = _selectedDeviceName == 'أخرى'
        ? _deviceNameController.text.trim()
        : _selectedDeviceName;

    // تحقق من نوع الخدمة وما إذا كان حقل نوع العطل مطلوباً
    bool requiresFaultType = _selectedServiceType == 'صيانة وإصلاح' || _selectedServiceType == 'بيع أجهزة طبية';
    
    if ((deviceName == null || deviceName.isEmpty) ||
        _descriptionController.text.isEmpty ||
        (requiresFaultType && _faultTypeController.text.trim().isEmpty) ||
        _selectedPriority == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى استكمال جميع الحقول المطلوبة والأولوية', textAlign: TextAlign.right),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // إذا لم يكن مطلوباً (تركيب، معايرة)، نملأ الحقل بنص افتراضي لتجنب المشاكل
    String finalFaultType = requiresFaultType ? _faultTypeController.text.trim() : 'لا يوجد';

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final hospitalName = userDoc.data()?['hospital_name'] ?? 'مستشفى غير معروف';
      final hospitalLogoUrl = userDoc.data()?['logo_url'] as String?;

      // التصنيف محمّل مسبقاً عند اختيار الجهاز — لا حاجة لاستعلام إضافي
      final deviceCategory = _selectedDeviceCategory ?? 'أخرى';
      final deviceDepartment = _selectedDeviceDepartment ?? 'أخرى';

      String? faultImageBase64;
      if (_selectedFaultImageBytes != null) {
        faultImageBase64 = base64Encode(_selectedFaultImageBytes!);
      }

      final newRequest = await FirebaseFirestore.instance.collection('maintenance_requests').add({
        'hospital_id': user.uid,
        'hospital_name': hospitalName,
        'hospital_logo_url': hospitalLogoUrl,
        'device_name': deviceName,
        'device_category': deviceCategory,     // ← يُستخدم للمطابقة مع تخصص المهندس
        'device_department': deviceDepartment,
        'device_image_url': _selectedDeviceImageUrl,
        'device_image_base64': _selectedDeviceImageBase64,
        'service_type': _selectedServiceType, // إضافة نوع الخدمة
        'fault_type': finalFaultType,
        'fault_image_base64': faultImageBase64,
        'priority': _selectedPriority,
        'description': _descriptionController.text.trim(),
        'status': 'open',
        'request_type': 'Public_Market',
        'assigned_engineer_id': null,
        'assigned_engineer_name': null,
        'created_at': FieldValue.serverTimestamp(),
      });

      // تحديث حالة الجهاز إلى 'faulty' فقط إذا كانت صيانة
      if (_selectedServiceType == 'صيانة وإصلاح') {
        try {
          final deviceQuery = await FirebaseFirestore.instance
              .collection('devices')
              .where('hospital_id', isEqualTo: user.uid)
              .where('name', isEqualTo: deviceName)
              .get();
          for (var doc in deviceQuery.docs) {
            await doc.reference.update({'status': 'faulty'});
          }
        } catch (_) {}
      }

      // إرسال إشعار للمهندسين
      await NotificationService.sendNotificationToEngineers(
        title: 'طلب $_selectedServiceType جديد',
        body: 'قام المستشفى $hospitalName بطلب $_selectedServiceType لجهاز $deviceName (التصنيف: $deviceCategory)',
        requestId: newRequest.id,
      );

      // إرسال إشعار للإدارة
      await NotificationService.sendAdminNotification(
        title: "طلب صيانة جديد",
        body: "قام المستشفى $hospitalName برفع طلب $_selectedServiceType لجهاز $deviceName.",
        type: "new_request",
        referenceId: newRequest.id,
      );

      // إرسال SMS للطلبات الطارئة
      if (_selectedPriority == 'عالية') {
        final engineersSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'engineer')
            .where('status', whereIn: ['approved', 'active'])
            .get();

        for (var doc in engineersSnapshot.docs) {
          final data = doc.data();
          if (data.containsKey('phone') && data['phone'] != null) {
            // لا ننتظر إرسال الـ SMS لكي لا يتعطل التطبيق
            SmsService.sendSms(
              targetPhone: data['phone'],
              message: "تنبيه طارئ من TechReex 🚨\nيوجد طلب $_selectedServiceType مستعجل من $hospitalName لجهاز $deviceName. نرجو الدخول لتقديم عرضك.",
            ).catchError((e) => debugPrint("SMS Error: $e"));
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال طلب الصيانة بنجاح!', textAlign: TextAlign.right), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ: ${e.toString()}', textAlign: TextAlign.right), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('إنشاء طلب صيانة'),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('اختيار الجهاز', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),

              // اختيار الجهاز مع تحميل تصنيفه فوراً
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('devices')
                    .where('hospital_id', isEqualTo: uid)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator();
                  }

                  final deviceDocs = snapshot.data?.docs ?? [];
                  // نبني قائمة من أسماء الأجهزة
                  final deviceNames = deviceDocs.map((doc) => doc['name'].toString()).toList();
                  if (!deviceNames.contains('أخرى')) deviceNames.add('أخرى');

                  if (_selectedDeviceName != null && !deviceNames.contains(_selectedDeviceName)) {
                    _selectedDeviceName = null;
                    _selectedDeviceCategory = null;
                    _selectedDeviceDepartment = null;
                  }

                  return DropdownButtonFormField<String>(
                    hint: const Text('اختر الجهاز المستهدف للصيانة'),
                    isExpanded: true,
                    value: _selectedDeviceName,
                    items: deviceNames.map((name) {
                      return DropdownMenuItem<String>(value: name, child: Text(name));
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedDeviceName = val;
                        _deviceNameController.clear();
                        // ← جلب تصنيف الجهاز مباشرة عند اختياره
                        if (val != null && val != 'أخرى') {
                          final matchingDoc = deviceDocs.where((doc) => doc['name'] == val).firstOrNull;
                          if (matchingDoc != null) {
                            final data = matchingDoc.data() as Map<String, dynamic>;
                            _selectedDeviceCategory = data['category'];
                            _selectedDeviceDepartment = data['department'];
                            _selectedDeviceImageUrl = data['image_url'];
                            _selectedDeviceImageBase64 = data['image_base64'];
                            _selectedDeviceData = data;
                          }
                        } else {
                          _selectedDeviceCategory = null;
                          _selectedDeviceDepartment = null;
                          _selectedDeviceImageUrl = null;
                          _selectedDeviceImageBase64 = null;
                          _selectedDeviceData = null;
                        }
                      });
                    },
                    decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                  );
                },
              ),

              // عرض التصنيف المحدد (للتأكيد البصري)
              if (_selectedDeviceCategory != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green),
                  ),
                  child: Text(
                    'تصنيف الجهاز: $_selectedDeviceCategory',
                    style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],

              if (_selectedDeviceName == 'أخرى') ...[
                const SizedBox(height: 15),
                TextField(
                  controller: _deviceNameController,
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    hintText: 'اكتب اسم الجهاز',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              const Text('نوع الخدمة المطلوبة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _selectedServiceType,
                isExpanded: true,
                items: _serviceTypes.map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedServiceType = val!;
                    _faultTypeController.clear();
                  });
                },
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),

              if (_selectedServiceType == 'صيانة وإصلاح' || _selectedServiceType == 'بيع أجهزة طبية') ...[
                const SizedBox(height: 20),
                Text(_selectedServiceType == 'صيانة وإصلاح' ? 'نوع العطل' : 'اسم قطعة الغيار أو الجهاز', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
                const SizedBox(height: 10),
                TextField(
                  controller: _faultTypeController,
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    hintText: _selectedServiceType == 'صيانة وإصلاح' ? 'اكتب نوع العطل (مثال: الشاشة لا تعمل...)' : 'اكتب اسم القطعة أو رقمها',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
              const SizedBox(height: 20),

              const Text('الأولوية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                hint: const Text('حدد الأولوية'),
                isExpanded: true,
                value: _selectedPriority,
                items: ['عالية', 'متوسطة', 'منخفضة']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (val) => setState(() => _selectedPriority = val),
                decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              ),

              const SizedBox(height: 20),
              const Text('وصف وتفاصيل الطلب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              TextField(
                controller: _descriptionController,
                maxLines: 4,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  hintText: 'اشرح تفاصيل طلبك هنا...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              
              // زر إضافة صورة العطل
              const Text('صورة توضيحية للطلب (اختياري)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickFaultImage,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    border: Border.all(color: const Color(0xFF5D8BF4), width: 1.5, style: BorderStyle.solid),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(_selectedFaultImageBytes == null ? Icons.add_a_photo_outlined : Icons.check_circle_outline, color: const Color(0xFF5D8BF4), size: 30),
                      const SizedBox(height: 8),
                      Text(
                        _selectedFaultImageBytes == null ? "التقط أو ارفع صورة توضح العطل" : "تم إرفاق الصورة: $_selectedFaultImageName",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _selectedFaultImageBytes == null ? Colors.grey[600] : Colors.green[700]),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 25),
              Align(
                alignment: Alignment.centerLeft,
                child: _isAiLoading
                    ? const CircularProgressIndicator()
                    : OutlinedButton.icon(
                        onPressed: () async {
                          final dName = _selectedDeviceName == 'أخرى'
                              ? _deviceNameController.text.trim()
                              : _selectedDeviceName;
                          if ((dName == null || dName.isEmpty) || _faultTypeController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('يرجى تحديد الجهاز ونوع العطل أولاً', textAlign: TextAlign.right),
                              backgroundColor: Colors.orange,
                            ));
                            return;
                          }
                          setState(() => _isAiLoading = true);
                          try {
                            final user = FirebaseAuth.instance.currentUser!;
                            final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
                            final hospitalName = userDoc.data()?['hospital_name'] ?? 'مستشفى';

                            final enhanced = await AiService.enhanceFaultDescription(
                              hospitalName: hospitalName,
                              deviceName: dName!,
                              faultType: _faultTypeController.text.trim(),
                              deviceData: _selectedDeviceData,
                              initialDescription: _descriptionController.text.trim(),
                            );
                            setState(() => _descriptionController.text = enhanced);
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('لم نتمكن من التحسين: $e')));
                            }
                          } finally {
                            setState(() => _isAiLoading = false);
                          }
                        },
                        icon: const Icon(Icons.auto_awesome, color: Colors.purple),
                        label: const Text('تحسين الوصف بالذكاء الاصطناعي', style: TextStyle(color: Colors.purple)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.purple),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton(
                        onPressed: _submitRequest,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                        child: const Text('إرسال الطلب', style: TextStyle(color: Colors.white, fontSize: 18)),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}