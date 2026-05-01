import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';

class UpdateIdentityScreen extends StatefulWidget {
  const UpdateIdentityScreen({super.key});

  @override
  State<UpdateIdentityScreen> createState() => _UpdateIdentityScreenState();
}

class _UpdateIdentityScreenState extends State<UpdateIdentityScreen> {
  int _currentStep = 0;
  bool _isLoading = false;

  // Controllers for Step 1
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
  final _addressController = TextEditingController();

  // Images for Step 2
  String? _idFrontBase64;
  String? _idBackBase64;
  String? _selfieBase64;
  String? _certBase64;

  // Status and Reasons
  String? _idCardStatus;
  String? _idCardReason;
  String? _selfieStatus;
  String? _selfieReason;
  String? _certStatus;
  String? _certReason;

  // To track changes
  bool _idCardChanged = false;
  bool _selfieChanged = false;
  bool _certChanged = false;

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
      final identityInfo = data['identity_info'] as Map<String, dynamic>? ?? {};
      
      setState(() {
        _idNumberController.text = identityInfo['id_number'] ?? '';
        _issuePlaceController.text = identityInfo['issue_place'] ?? '';
        _issueDateController.text = identityInfo['issue_date'] ?? '';
        _expiryDateController.text = identityInfo['expiry_date'] ?? '';
        _birthPlaceController.text = identityInfo['birth_place'] ?? '';
        _birthDateController.text = identityInfo['birth_date'] ?? '';
        
        _cityController.text = identityInfo['city'] ?? '';
        _districtController.text = identityInfo['district'] ?? '';
        _areaController.text = identityInfo['area'] ?? '';
        _addressController.text = identityInfo['address'] ?? '';

        _idFrontBase64 = data['id_card_front_base64'] ?? data['id_card_base64'];
        _idBackBase64 = data['id_card_back_base64'];
        _selfieBase64 = data['selfie_id_base64'];
        _certBase64 = data['cert_base64'];

        _idCardStatus = data['id_card_status'];
        _idCardReason = data['id_card_status_reason'];
        _selfieStatus = data['selfie_status'];
        _selfieReason = data['selfie_status_reason'];
        _certStatus = data['cert_status'];
        _certReason = data['cert_status_reason'];
        
        _idCardChanged = false;
        _selfieChanged = false;
        _certChanged = false;
      });
    }
  }

  Future<void> _pickImage(String type) async {
    try {
      String base64Image;
      
      final ImagePicker picker = ImagePicker();
      
      if (type == 'selfie') {
        // استخدام الكاميرا المباشرة
        final XFile? image = await picker.pickImage(source: ImageSource.camera, imageQuality: 40, maxWidth: 800);
        if (image == null) return;
        final bytes = await image.readAsBytes();
        base64Image = base64Encode(bytes);
      } else {
        // استخدام معرض الصور مع ضغط الصورة لتفادي خطأ حجم Firestore
        final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 40, maxWidth: 800);
        if (image == null) return;
        final bytes = await image.readAsBytes();
        base64Image = base64Encode(bytes);
      }
      
      setState(() {
        if (type == 'front') { _idFrontBase64 = base64Image; _idCardChanged = true; }
        if (type == 'back') { _idBackBase64 = base64Image; _idCardChanged = true; }
        if (type == 'selfie') { _selfieBase64 = base64Image; _selfieChanged = true; }
        if (type == 'cert') { _certBase64 = base64Image; _certChanged = true; }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خطأ في التقاط أو اختيار الصورة', textAlign: TextAlign.right)));
      }
    }
  }

  Future<void> _saveData() async {
    if (_idFrontBase64 == null || _selfieBase64 == null || _certBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى إرفاق الصور الأساسية', textAlign: TextAlign.right), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      
      Map<String, dynamic> updates = {
        'identity_info': {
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
          'address': _addressController.text,
        },
        'status': 'pending', // Re-evaluate overall by admin
      };

      if (_idCardChanged) {
        updates['id_card_front_base64'] = _idFrontBase64;
        updates['id_card_base64'] = _idFrontBase64; // backward compat
        updates['id_card_back_base64'] = _idBackBase64;
        updates['id_card_status'] = 'pending';
        updates['id_card_status_reason'] = FieldValue.delete();
      }
      if (_selfieChanged) {
        updates['selfie_id_base64'] = _selfieBase64;
        updates['selfie_status'] = 'pending';
        updates['selfie_status_reason'] = FieldValue.delete();
      }
      if (_certChanged) {
        updates['cert_base64'] = _certBase64;
        updates['cert_status'] = 'pending';
        updates['cert_status_reason'] = FieldValue.delete();
      }

      await FirebaseFirestore.instance.collection('users').doc(uid).update(updates);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث البيانات بنجاح', textAlign: TextAlign.right), backgroundColor: Colors.green));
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
        title: const Text('تحديث بيانات الهوية', style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(icon: const Icon(Icons.sync, color: Color(0xFF5D8BF4)), onPressed: _loadExistingData),
        ],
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
          const Center(child: Text("قم بتعبئة بياناتك الشخصية", style: TextStyle(color: Colors.grey, fontSize: 14))),
          const SizedBox(height: 30),
          
          const Text("بيانات الهوية", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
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
          const Text("بيانات الإقامة", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          _buildTextField(_countryController, "الدولة", Icons.public_outlined),
          _buildTextField(_cityController, "المدينة", Icons.location_on_outlined),
          _buildTextField(_districtController, "المديرية", Icons.map_outlined),
          _buildTextField(_areaController, "المنطقة", Icons.holiday_village_outlined),
          _buildTextField(_addressController, "عنوان الإقامة الحالي", Icons.home_work_outlined),
          
          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: () => setState(() => _currentStep = 1),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D8BF4), // TechReex Blue button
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
          const Center(child: Text("قم بإرفاق صور وأوراق الإثباتات", style: TextStyle(color: Colors.grey, fontSize: 14))),
          const SizedBox(height: 30),
          
          const Text("صورة الهوية", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(child: _buildImageUploadBtn("صورة الهوية الخلفية", Icons.credit_card_outlined, _idBackBase64, () => _pickImage('back'), status: _idCardStatus)),
              const SizedBox(width: 15),
              Expanded(child: _buildImageUploadBtn("صورة الهوية الأمامية", Icons.badge_outlined, _idFrontBase64, () => _pickImage('front'), status: _idCardStatus)),
            ],
          ),
          if (_idCardStatus == 'rejected' && _idCardReason != null)
             Padding(padding: const EdgeInsets.only(top: 8), child: Text("سبب الرفض: $_idCardReason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 13))),
          const SizedBox(height: 25),
          
          const Text("صورة سيلفي مع الهوية", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const Text("سيتم استخدام صورتك للمطابقة فقط", style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 15),
          _buildImageUploadBtn("التقط سيلفي مع الهوية", Icons.camera_front_outlined, _selfieBase64, () => _pickImage('selfie'), fullWidth: true, status: _selfieStatus),
          if (_selfieStatus == 'rejected' && _selfieReason != null)
             Padding(padding: const EdgeInsets.only(top: 8), child: Text("سبب الرفض: $_selfieReason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 13))),
          
          const SizedBox(height: 25),
          const Text("المؤهل الأكاديمي", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 15),
          _buildImageUploadBtn("صورة الشهادة الجامعية", Icons.school_outlined, _certBase64, () => _pickImage('cert'), fullWidth: true, status: _certStatus),
          if (_certStatus == 'rejected' && _certReason != null)
             Padding(padding: const EdgeInsets.only(top: 8), child: Text("سبب الرفض: $_certReason", textAlign: TextAlign.right, style: const TextStyle(color: Colors.red, fontSize: 13))),
          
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
                child: const Text("تحديث بيانات الهوية", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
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

  Widget _buildTextField(TextEditingController controller, String label, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(15),
      ),
      child: TextField(
        controller: controller,
        textAlign: TextAlign.right,
        style: const TextStyle(color: Colors.black87),
        decoration: InputDecoration(
          hintText: label,
          hintStyle: const TextStyle(color: Colors.grey),
          prefixIcon: Icon(icon, color: const Color(0xFF5D8BF4)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(17),
        ),
      ),
    );
  }

  Widget _buildImageUploadBtn(String title, IconData icon, String? base64Img, VoidCallback onTap, {bool fullWidth = false, String? status}) {
    final isAccepted = status == 'accepted';
    final isRejected = status == 'rejected';

    return GestureDetector(
      onTap: isAccepted ? null : onTap, // Disable if accepted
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
              isAccepted ? "تم قبول الوثيقة" : title,
              style: TextStyle(
                color: isAccepted ? Colors.green : (isRejected ? Colors.red : Colors.black87),
                fontSize: 13,
                fontWeight: FontWeight.bold
              )
            ),
            if (isRejected)
               const Text("اضغط لتعديل الصورة المرفوضة", style: TextStyle(color: Colors.red, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
