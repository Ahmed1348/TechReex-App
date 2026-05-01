import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';
import '../../../../services/ai_service.dart';

class UserCreateRequestScreen extends StatefulWidget {
  const UserCreateRequestScreen({super.key});

  @override
  State<UserCreateRequestScreen> createState() => _UserCreateRequestScreenState();
}

class _UserCreateRequestScreenState extends State<UserCreateRequestScreen> {
  // ← بيانات الجهاز المختار (تُحمَّل فور الاختيار) ←
  String? _selectedDevice;
  String? _selectedDeviceCategory;
  String? _selectedDeviceDepartment;
  Map<String, dynamic>? _selectedDeviceData;

  final _faultTypeController = TextEditingController();
  String? _selectedPriority;
  final _descriptionController = TextEditingController();
  final _deviceNameController = TextEditingController();
  bool _isLoading = false;
  bool _isAiLoading = false;

  Uint8List? _selectedFileBytes;
  String? _fileName;

  String? _hospitalId;
  String? _hospitalName;
  String? _department;

  @override
  void initState() {
    super.initState();
    _loadUserConfig();
  }

  Future<void> _loadUserConfig() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      setState(() {
        _hospitalId = doc.data()?['parent_hospital_id'];
        _hospitalName = doc.data()?['hospital_name'];
        _department = doc.data()?['department'];
      });
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
      allowMultiple: false,
    );
    if (result != null && result.files.isNotEmpty) {

      setState(() {
        _selectedFileBytes = result.files.first.bytes;
        _fileName = result.files.first.name;
      });
    }
  }

  Future<void> _submitRequest() async {
    final deviceName = (_selectedDevice == null || _selectedDevice == 'أخرى')
        ? _deviceNameController.text.trim()
        : _selectedDevice!;

    if (deviceName.isEmpty ||
        _descriptionController.text.isEmpty ||
        _faultTypeController.text.trim().isEmpty ||
        _selectedPriority == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى استكمال جميع الحقول', textAlign: TextAlign.right),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_hospitalId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('هناك مشكلة في بيانات الحساب. يرجى المحاولة لاحقاً.', textAlign: TextAlign.right),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;

      // ← التصنيف محمّل مسبقاً عند اختيار الجهاز — ضمان المطابقة الصحيحة
      final deviceCategory = _selectedDeviceCategory ?? 'أخرى';
      final deviceDepartment = _selectedDeviceDepartment ?? _department ?? 'أخرى';

      String? faultImageBase64;
      if (_selectedFileBytes != null) {
        faultImageBase64 = base64Encode(_selectedFileBytes!);
      }

      await FirebaseFirestore.instance.collection('maintenance_requests').add({
        'hospital_id': _hospitalId,
        'hospital_name': _hospitalName ?? 'مستشفى',
        'device_name': deviceName,
        'device_category': deviceCategory,      // ← للمطابقة مع تخصص المهندس
        'device_department': deviceDepartment,
        'fault_type': _faultTypeController.text.trim(),
        'priority': _selectedPriority,
        'description': _descriptionController.text.trim(),
        'status': 'open',
        'request_type': 'Pending_Admin',
        'created_by_uid': user.uid,
        'fault_image_base64': faultImageBase64,
        'assigned_engineer_id': null,
        'assigned_engineer_name': null,
        'created_at': FieldValue.serverTimestamp(),
      });

      // تحديث حالة الجهاز إلى 'faulty'
      try {
        final deviceQuery = await FirebaseFirestore.instance
            .collection('devices')
            .where('hospital_id', isEqualTo: _hospitalId)
            .where('name', isEqualTo: deviceName)
            .get();
        for (var doc in deviceQuery.docs) {
          await doc.reference.update({'status': 'faulty'});
        }
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم رفع الطلب لإدارة المستشفى بنجاح!', textAlign: TextAlign.right),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: ${e.toString()}', textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }

    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الإبلاغ عن عطل'),
        centerTitle: true,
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
              const Text('اختيار الجهاز الخاص بقسمك',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),

              // ← قائمة الأجهزة مع تحميل تصنيفها فوراً عند الاختيار
              if (_hospitalId != null && _department != null)
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('devices')
                      .where('hospital_id', isEqualTo: _hospitalId)
                      .where('department', isEqualTo: _department)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const LinearProgressIndicator();
                    }

                    final deviceDocs = snapshot.data?.docs ?? [];
                    final deviceNames = deviceDocs.map((doc) => doc['name'].toString()).toList();
                    if (!deviceNames.contains('أخرى')) deviceNames.add('أخرى');

                    if (_selectedDevice != null && !deviceNames.contains(_selectedDevice)) {
                      _selectedDevice = null;
                      _selectedDeviceCategory = null;
                      _selectedDeviceDepartment = null;
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          hint: const Text('اختر الجهاز المستهدف للصيانة'),
                          isExpanded: true,
                          value: _selectedDevice,
                          items: deviceNames.map((name) {
                            return DropdownMenuItem<String>(value: name, child: Text(name));
                          }).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedDevice = val;
                              _deviceNameController.clear();
                              // ← جلب تصنيف الجهاز فور الاختيار
                              if (val != null && val != 'أخرى') {
                                final match = deviceDocs.where((d) => d['name'] == val).firstOrNull;
                                if (match != null) {
                                  final data = match.data() as Map<String, dynamic>;
                                  _selectedDeviceCategory = data['category'];
                                  _selectedDeviceDepartment = data['department'];
                                  _selectedDeviceData = data;
                                }
                              } else {
                                _selectedDeviceCategory = null;
                                _selectedDeviceDepartment = null;
                                _selectedDeviceData = null;
                              }
                            });
                          },
                          decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                        ),
                        // ← شريط بصري يؤكد التصنيف المحمّل
                        if (_selectedDeviceCategory != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green),
                            ),
                            child: Text(
                              'تصنيف الجهاز: $_selectedDeviceCategory',
                              style: const TextStyle(
                                  color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                )
              else
                const LinearProgressIndicator(),

              if (_selectedDevice == 'أخرى') ...[
                const SizedBox(height: 15),
                TextField(
                  controller: _deviceNameController,
                  decoration: InputDecoration(
                    hintText: 'اكتب اسم الجهاز يدوياً',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              const Text('نوع العطل',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              TextField(
                controller: _faultTypeController,
                decoration: InputDecoration(
                  hintText: 'اكتب نوع العطل (مثال: الشاشة لا تعمل، عطل ميكانيكي...)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),

              const Text('الأولوية',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                hint: const Text('حدد الأولوية'),
                isExpanded: true,
                value: _selectedPriority,
                items: ['عالية', 'متوسطة', 'منخفضة']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (val) => setState(() => _selectedPriority = val),
                decoration:
                    InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              ),

              const SizedBox(height: 20),
              const Text('وصف العطل',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              TextField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'اشرح المشكلة باختصار...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),

              // زر الذكاء الاصطناعي
              Align(
                alignment: Alignment.centerRight,
                child: _isAiLoading
                    ? const CircularProgressIndicator()
                    : OutlinedButton.icon(
                        onPressed: () async {
                          final dName = (_selectedDevice == null || _selectedDevice == 'أخرى')
                              ? _deviceNameController.text.trim()
                              : _selectedDevice!;
                          if (dName.isEmpty || _faultTypeController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('يرجى تحديد الجهاز ونوع العطل أولاً',
                                  textAlign: TextAlign.right),
                              backgroundColor: Colors.orange,
                            ));
                            return;
                          }
                          setState(() => _isAiLoading = true);
                          try {
                            final enhanced = await AiService.enhanceFaultDescription(
                              hospitalName: _hospitalName ?? 'مستشفى',
                              deviceName: dName,
                              faultType: _faultTypeController.text.trim(),
                              deviceData: _selectedDeviceData,
                              initialDescription: _descriptionController.text.trim(),
                            );
                            setState(() => _descriptionController.text = enhanced);
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text('لم نتمكن من التحسين: $e')));
                            }
                          } finally {
                            setState(() => _isAiLoading = false);
                          }
                        },
                        icon: const Icon(Icons.auto_awesome, color: Colors.purple),
                        label: const Text('تحسين الوصف بالذكاء الاصطناعي',
                            style: TextStyle(color: Colors.purple)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.purple),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
              ),

              const SizedBox(height: 20),
              const Text('إرفاق صورة العطل (اختياري)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickFile,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    border: Border.all(color: Colors.grey[400]!),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.add_a_photo_outlined, size: 40, color: Colors.grey[600]),
                      const SizedBox(height: 5),
                      Text(_fileName ?? 'اضغط هنا لاختيار صورة',
                          style: TextStyle(color: Colors.grey[800])),
                    ],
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
                        child: const Text('رفع الطلب للمدير',
                            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
