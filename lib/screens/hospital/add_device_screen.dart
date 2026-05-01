import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import '../../utils/constants.dart';

class AddDeviceScreen extends StatefulWidget {
  const AddDeviceScreen({super.key});

  @override
  State<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends State<AddDeviceScreen> {
  // General Info
  final _nameController = TextEditingController();
  String? _selectedCategory;
  final _locationController = TextEditingController();
  
  // Manufacturer Info
  final _manufacturerController = TextEditingController();
  final _modelController = TextEditingController();
  final _serialController = TextEditingController();
  final _yearController = TextEditingController();

  String? _selectedDepartment;
  String? _selectedStatus;

  final List<String> _departments = [
    'قسم الطوارئ',
    'وحدة العناية المركزة',
    'العمليات',
    'الأشعة',
    'المختبر',
    'العيادات الخارجية',
    'أخرى'
  ];

  final List<String> _statuses = [
    'يعمل',
    'خارج الخدمة',
    'يحتاج صيانة'
  ];

  bool _isLoading = false;

  // صورة الجهاز
  Uint8List? _selectedImageBytes;
  String? _selectedImageName;

  Future<void> _pickImage() async {
    final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
    if (result != null && result.files.isNotEmpty) {

      setState(() {
        _selectedImageBytes = result.files.first.bytes;
        _selectedImageName = result.files.first.name;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _manufacturerController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _saveDevice() async {
    if (_nameController.text.isEmpty ||
        _selectedCategory == null ||
        _selectedDepartment == null ||
        _locationController.text.isEmpty ||
        _selectedStatus == null ||
        _manufacturerController.text.isEmpty ||
        _modelController.text.isEmpty ||
        _serialController.text.isEmpty ||
        _yearController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("يرجى ملء جميع الحقول المطلوبة", textAlign: TextAlign.right), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;

      String? imageBase64;
      if (_selectedImageBytes != null) {
        imageBase64 = base64Encode(_selectedImageBytes!);
      }

      await FirebaseFirestore.instance.collection('devices').add({
        'hospital_id': uid,
        'name': _nameController.text.trim(),
        'category': _selectedCategory,
        'department': _selectedDepartment,
        'location': _locationController.text.trim(),
        'status': _selectedStatus,
        'manufacturer': _manufacturerController.text.trim(),
        'model': _modelController.text.trim(),
        'serial_number': _serialController.text.trim(),
        'manufacture_year': _yearController.text.trim(),
        'image_base64': imageBase64,
        'added_at': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم إضافة الجهاز بنجاح!", textAlign: TextAlign.right), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("خطأ: ${e.toString()}"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("إضافة جهاز طبي جديد"),
        centerTitle: true,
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
              const Text("المعلومات العامة", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 15),
              _buildTextField(_nameController, "اسم الجهاز", Icons.biotech),
              _buildDropdownField(
                "التصنيف", 
                Icons.category, 
                AppConstants.deviceCategories, 
                _selectedCategory,
                (val) => setState(() => _selectedCategory = val)
              ),
              _buildDropdownField(
                "القسم", 
                Icons.room_preferences, 
                _departments, 
                _selectedDepartment,
                (val) => setState(() => _selectedDepartment = val)
              ),
              _buildTextField(_locationController, "الموقع", Icons.location_on),
              _buildDropdownField(
                "الحالة التشغيلية", 
                Icons.power_settings_new, 
                _statuses, 
                _selectedStatus,
                (val) => setState(() => _selectedStatus = val)
              ),

              const SizedBox(height: 10),
              // قسم صورة الجهاز
              const Text("صورة الجهاز (اختياري)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickImage,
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
                      Icon(_selectedImageBytes == null ? Icons.add_a_photo_outlined : Icons.check_circle_outline, color: const Color(0xFF5D8BF4), size: 30),
                      const SizedBox(height: 8),
                      Text(
                        _selectedImageBytes == null ? "التقط أو ارفع صورة الجهاز الحقيقي" : "تم اختيار الصورة: $_selectedImageName",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _selectedImageBytes == null ? Colors.grey[600] : Colors.green[700]),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 25),
              const Text("معلومات الشركة المصنعة", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 15),
              _buildTextField(_manufacturerController, "الشركة المصنعة", Icons.factory),
              _buildTextField(_modelController, "الموديل", Icons.device_hub),
              _buildTextField(_serialController, "الرقم التسلسلي", Icons.numbers),
              _buildTextField(_yearController, "سنة الصنع", Icons.calendar_today, isNumber: true),

              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _saveDevice,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("حفظ الجهاز", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isNumber = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextField(
        controller: controller,
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF1E3A8A)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildDropdownField(String label, IconData icon, List<String> items, String? selectedValue, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: DropdownButtonFormField<String>(
        value: selectedValue,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF1E3A8A)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        isExpanded: true,
        items: items.map((String val) {
          return DropdownMenuItem<String>(
            value: val,
            child: Text(val),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }
}