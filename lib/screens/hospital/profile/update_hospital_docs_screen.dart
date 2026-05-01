import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';

class UpdateHospitalDocsScreen extends StatefulWidget {
  const UpdateHospitalDocsScreen({super.key});

  @override
  State<UpdateHospitalDocsScreen> createState() => _UpdateHospitalDocsScreenState();
}

class _UpdateHospitalDocsScreenState extends State<UpdateHospitalDocsScreen> {
  int _currentStep = 0;
  bool _isLoading = false;

  // --- Step 1: Text Fields ---
  // Hospital specific
  final _addressController = TextEditingController();

  // Admin Identity
  final _idTypeController = TextEditingController(text: 'بطاقة شخصية');
  final _nationalityController = TextEditingController(text: 'يمني');
  final _idNumberController = TextEditingController();
  final _issuePlaceController = TextEditingController();
  final _issueDateController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _birthPlaceController = TextEditingController();
  final _birthDateController = TextEditingController();
  
  final _countryController = TextEditingController(text: 'اليمن');
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  final _areaController = TextEditingController();

  // --- Step 2: Files ---
  String? _licenseBase64;
  String? _licenseFileName;
  
  String? _idFrontBase64;
  String? _idBackBase64;
  String? _selfieBase64;

  // Status and Reasons
  String? _licenseStatus;
  String? _licenseReason;
  String? _idCardStatus;
  String? _idCardReason;
  String? _selfieStatus;
  String? _selfieReason;

  bool _licenseChanged = false;
  bool _idCardChanged = false;
  bool _selfieChanged = false;

  @override
  void initState() {
    super.initState();
    _loadExistingData();
  }

  Future<void> _loadExistingData() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      final identityInfo = data['admin_identity_info'] as Map<String, dynamic>? ?? {};

      setState(() {
        // Hospital Info
        _addressController.text = data['address'] ?? '';
        
        // Admin Info
        _idNumberController.text = identityInfo['id_number'] ?? '';
        _issuePlaceController.text = identityInfo['issue_place'] ?? '';
        _issueDateController.text = identityInfo['issue_date'] ?? '';
        _expiryDateController.text = identityInfo['expiry_date'] ?? '';
        _birthPlaceController.text = identityInfo['birth_place'] ?? '';
        _birthDateController.text = identityInfo['birth_date'] ?? '';
        _countryController.text = identityInfo['country'] ?? 'اليمن';
        _cityController.text = identityInfo['city'] ?? '';
        _districtController.text = identityInfo['district'] ?? '';
        _areaController.text = identityInfo['area'] ?? '';

        // Files
        _licenseBase64 = data['license_base64'];
        _licenseFileName = data['license_file_name'];
        _idFrontBase64 = data['admin_id_front_base64'];
        _idBackBase64 = data['admin_id_back_base64'];
        _selfieBase64 = data['admin_selfie_base64'];

        // Statuses
        _licenseStatus = data['license_status'];
        _licenseReason = data['license_status_reason'];
        _idCardStatus = data['admin_id_status'];
        _idCardReason = data['admin_id_status_reason'];
        _selfieStatus = data['admin_selfie_status'];
        _selfieReason = data['admin_selfie_status_reason'];
        
        _licenseChanged = false;
        _idCardChanged = false;
        _selfieChanged = false;
      });
    }
  }

  Future<void> _pickFile(String type) async {
    try {
      String base64String;
      String? fileName;

      final ImagePicker picker = ImagePicker();

      if (type == 'selfie') {
        // فتح الكاميرا المباشرة مع ضغط الصورة
        final XFile? image = await picker.pickImage(source: ImageSource.camera, imageQuality: 40, maxWidth: 800);
        if (image == null) return;
        final bytes = await image.readAsBytes();
        base64String = base64Encode(bytes);
      } else if (type == 'front' || type == 'back') {
        // استخدام معرض الصور مع الضغط لصور الهوية
        final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 40, maxWidth: 800);
        if (image == null) return;
        final bytes = await image.readAsBytes();
        base64String = base64Encode(bytes);
      } else {
        // فتح الملفات للترخيص (لأنه قد يكون PDF)
        final result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf', 'jpg', 'png'],
          withData: true,
        );
        if (result == null || result.files.single.bytes == null) return;
        
        // التحقق من حجم الملف للترخيص (اختياري، يفضل أقل من 500KB)
        final fileBytes = result.files.single.bytes!;
        if (fileBytes.length > 800000) {
           if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حجم ملف الترخيص كبير جداً، يرجى اختيار ملف أصغر حجماً', textAlign: TextAlign.right)));
           return;
        }
        
        base64String = base64Encode(fileBytes);
        fileName = result.files.single.name;
      }
      
      setState(() {
        if (type == 'license') {
          _licenseBase64 = base64String;
          _licenseFileName = fileName;
          _licenseChanged = true;
        } else if (type == 'front') {
          _idFrontBase64 = base64String;
          _idCardChanged = true;
        } else if (type == 'back') {
          _idBackBase64 = base64String;
          _idCardChanged = true;
        } else if (type == 'selfie') {
          _selfieBase64 = base64String;
          _selfieChanged = true;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خطأ في التقاط أو اختيار الملف', textAlign: TextAlign.right)));
      }
    }
  }

  Future<void> _saveData() async {
    if (_addressController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى إدخال عنوان المنشأة', textAlign: TextAlign.right), backgroundColor: Colors.red));
      return;
    }
    
    if (_licenseBase64 == null || _idFrontBase64 == null || _idBackBase64 == null || _selfieBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى إرفاق جميع الصور والوثائق المطلوبة', textAlign: TextAlign.right), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      
      Map<String, dynamic> updates = {
        'address': _addressController.text.trim(),
        'admin_identity_info': {
          'id_type': _idTypeController.text,
          'nationality': _nationalityController.text,
          'id_number': _idNumberController.text,
          'issue_place': _issuePlaceController.text,
          'issue_date': _issueDateController.text,
          'expiry_date': _expiryDateController.text,
          'birth_place': _birthPlaceController.text,
          'birth_date': _birthDateController.text,
          'country': _countryController.text,
          'city': _cityController.text,
          'district': _districtController.text,
          'area': _areaController.text,
        },
        'status': 'pending', // بانتظار مراجعة الإدارة
      };

      if (_licenseChanged) {
        updates['license_base64'] = _licenseBase64;
        updates['license_file_name'] = _licenseFileName;
        updates['license_status'] = 'pending';
        updates['license_status_reason'] = FieldValue.delete();
      }
      
      if (_idCardChanged) {
        updates['admin_id_front_base64'] = _idFrontBase64;
        updates['admin_id_back_base64'] = _idBackBase64;
        updates['admin_id_status'] = 'pending';
        updates['admin_id_status_reason'] = FieldValue.delete();
      }

      if (_selfieChanged) {
        updates['admin_selfie_base64'] = _selfieBase64;
        updates['admin_selfie_status'] = 'pending';
        updates['admin_selfie_status_reason'] = FieldValue.delete();
      }

      await FirebaseFirestore.instance.collection('users').doc(uid).update(updates);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث البيانات وتقديم الطلب للمراجعة', textAlign: TextAlign.right), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ في الحفظ: $e', textAlign: TextAlign.right), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('استكمال بيانات التوثيق', style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: _currentStep == 0 ? _buildStep1() : _buildStep2(),
      ),
    );
  }

  Widget _buildStep1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: Text("الخطوة الأولى", style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 20, fontWeight: FontWeight.bold))),
          const Center(child: Text("الموقع الجغرافي وبيانات هوية المسؤول", style: TextStyle(color: Colors.grey, fontSize: 14))),
          const SizedBox(height: 30),
          
          const Text("موقع المنشأة", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          _buildTextField(_addressController, "الموقع التفصيلي للمنشأة", Icons.location_on_outlined),
          
          const SizedBox(height: 30),
          const Text("بيانات هوية مدير النظام", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          _buildTextField(_idTypeController, "نوع الهوية", Icons.badge_outlined),
          _buildTextField(_nationalityController, "الجنسية", Icons.flag_outlined),
          _buildTextField(_idNumberController, "رقم البطاقة الشخصية", Icons.numbers_outlined),
          _buildTextField(_issuePlaceController, "جهة إصدار الهوية", Icons.account_balance_outlined),
          _buildTextField(_issueDateController, "تاريخ إصدار الهوية", Icons.calendar_month_outlined),
          _buildTextField(_expiryDateController, "تاريخ انتهاء الهوية", Icons.event_busy_outlined),
          _buildTextField(_birthPlaceController, "مكان الميلاد", Icons.location_city_outlined),
          _buildTextField(_birthDateController, "تاريخ الميلاد", Icons.cake_outlined),
          
          const SizedBox(height: 30),
          const Text("بيانات إقامة مدير النظام", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          _buildTextField(_countryController, "الدولة", Icons.public_outlined),
          _buildTextField(_cityController, "المدينة", Icons.location_on_outlined),
          _buildTextField(_districtController, "المديرية", Icons.map_outlined),
          _buildTextField(_areaController, "المنطقة", Icons.holiday_village_outlined),
          
          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: () => setState(() => _currentStep = 1),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D8BF4),
              minimumSize: const Size(double.infinity, 55),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            child: const Text("استمرار", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: Text("الخطوة الأخيرة", style: TextStyle(color: Color(0xFF1E3A8A), fontSize: 20, fontWeight: FontWeight.bold))),
          const Center(child: Text("وثائق المنشأة وصور هوية المسؤول", style: TextStyle(color: Colors.grey, fontSize: 14))),
          const SizedBox(height: 30),

          const Text("الوثائق الرسمية للمنشأة", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          _buildUploadCard(
            title: "السجل التجاري أو الترخيص",
            icon: Icons.file_present_rounded,
            fileName: _licenseFileName ?? (_licenseBase64 != null ? "تم رفع الملف مسبقاً" : "اختر ملف (PDF, JPG, PNG)"),
            status: _licenseStatus,
            reason: _licenseReason,
            onTap: () => _pickFile('license'),
          ),

          const SizedBox(height: 30),
          const Text("صورة هوية مدير النظام", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(child: _buildImageUploadBtn("الهوية من الخلف", Icons.credit_card_outlined, _idBackBase64, () => _pickFile('back'), status: _idCardStatus)),
              const SizedBox(width: 15),
              Expanded(child: _buildImageUploadBtn("الهوية من الأمام", Icons.badge_outlined, _idFrontBase64, () => _pickFile('front'), status: _idCardStatus)),
            ],
          ),
          if (_idCardStatus == 'rejected' && _idCardReason != null)
             Padding(padding: const EdgeInsets.only(top: 8), child: Text("سبب الرفض: $_idCardReason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 13))),
          
          const SizedBox(height: 25),
          const Text("صورة سيلفي للمدير مع الهوية", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const Text("مطلوب للتحقق والمطابقة", style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 15),
          _buildImageUploadBtn("التقط سيلفي مع الهوية", Icons.camera_front_outlined, _selfieBase64, () => _pickFile('selfie'), fullWidth: true, status: _selfieStatus),
          if (_selfieStatus == 'rejected' && _selfieReason != null)
             Padding(padding: const EdgeInsets.only(top: 8), child: Text("سبب الرفض: $_selfieReason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 13))),
          
          const SizedBox(height: 40),
          _isLoading 
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF5D8BF4)))
            : ElevatedButton(
                onPressed: _saveData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D8BF4),
                  minimumSize: const Size(double.infinity, 55),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: const Text("تحديث البيانات وتقديم للمراجعة", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
          const SizedBox(height: 15),
          OutlinedButton(
            onPressed: () => setState(() => _currentStep = 0),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF5D8BF4)),
              minimumSize: const Size(double.infinity, 55),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
            child: const Text("رجوع", style: TextStyle(color: Color(0xFF5D8BF4), fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(15)),
      child: TextField(
        controller: controller,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: const Color(0xFF5D8BF4)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(17),
        ),
      ),
    );
  }

  Widget _buildUploadCard({
    required String title,
    required IconData icon,
    required String fileName,
    String? status,
    String? reason,
    required VoidCallback onTap,
  }) {
    final isAccepted = status == 'accepted';
    final isRejected = status == 'rejected';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: isAccepted ? null : onTap,
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              border: Border.all(color: isAccepted ? Colors.green : (isRejected ? Colors.red : Colors.grey[300]!), width: 2),
              borderRadius: BorderRadius.circular(12),
              color: isAccepted ? Colors.green.withOpacity(0.05) : (isRejected ? Colors.red.withOpacity(0.05) : Colors.grey[50]),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (isAccepted)
                  const Icon(Icons.check_circle, color: Colors.green)
                else if (isRejected)
                  const Icon(Icons.cancel, color: Colors.red)
                else
                  Icon(icon, color: const Color(0xFF5D8BF4)),
                
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 5),
                      Text(
                        isAccepted ? "مقبولة" : fileName,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 12, color: isAccepted ? Colors.green : Colors.grey[600]),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isRejected && reason != null)
           Padding(
             padding: const EdgeInsets.only(top: 8, right: 10),
             child: Text("سبب الرفض: $reason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 12)),
           ),
      ],
    );
  }

  Widget _buildImageUploadBtn(String title, IconData icon, String? base64Img, VoidCallback onTap, {bool fullWidth = false, String? status}) {
    final isAccepted = status == 'accepted';
    final isRejected = status == 'rejected';

    return GestureDetector(
      onTap: isAccepted ? null : onTap,
      child: Container(
        height: 120,
        width: fullWidth ? double.infinity : null,
        decoration: BoxDecoration(
          color: isAccepted ? Colors.green.withOpacity(0.05) : (isRejected ? Colors.red.withOpacity(0.05) : Colors.grey[100]),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isAccepted ? Colors.green : (isRejected ? Colors.red : (base64Img != null ? const Color(0xFF5D8BF4) : Colors.transparent)),
            width: 2
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isAccepted)
              const Icon(Icons.verified, color: Colors.green, size: 40)
            else if (base64Img != null)
              const Icon(Icons.check_circle, color: Color(0xFF5D8BF4), size: 40)
            else
              Icon(icon, color: isRejected ? Colors.red : const Color(0xFF5D8BF4), size: 40),
            const SizedBox(height: 10),
            Text(
              isAccepted ? "مقبولة" : title,
              style: TextStyle(
                color: isAccepted ? Colors.green : (isRejected ? Colors.red : Colors.black87),
                fontSize: 13,
                fontWeight: FontWeight.bold
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
