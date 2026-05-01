import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../utils/constants.dart';

class EditDeviceScreen extends StatefulWidget {
  final String deviceId;
  final Map<String, dynamic> deviceData;

  const EditDeviceScreen({super.key, required this.deviceId, required this.deviceData});

  @override
  State<EditDeviceScreen> createState() => _EditDeviceScreenState();
}

class _EditDeviceScreenState extends State<EditDeviceScreen> {
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _manufacturerController = TextEditingController();
  final _modelController = TextEditingController();
  final _serialController = TextEditingController();
  final _yearController = TextEditingController();

  String? _selectedCategory;
  String? _selectedDepartment;
  String? _selectedStatus;

  bool _isLoading = false;

  final List<String> _departments = [
    'قسم الطوارئ',
    'وحدة العناية المركزة',
    'العمليات',
    'الأشعة',
    'المختبر',
    'العيادات الخارجية',
    'أخرى'
  ];

  final List<String> _statuses = ['يعمل', 'خارج الخدمة', 'يحتاج صيانة'];

  @override
  void initState() {
    super.initState();
    // Pre-fill with existing data
    final d = widget.deviceData;
    _nameController.text = d['name'] ?? '';
    _locationController.text = d['location'] ?? '';
    _manufacturerController.text = d['manufacturer'] ?? '';
    _modelController.text = d['model'] ?? '';
    _serialController.text = d['serial_number'] ?? '';
    _yearController.text = d['manufacture_year'] ?? '';
    _selectedCategory = d['category'];
    _selectedDepartment = d['department'];
    _selectedStatus = d['status'];

    // Normalize status values to match Arabic labels 
    if (_selectedStatus == 'working') _selectedStatus = 'يعمل';
    if (_selectedStatus == 'faulty') _selectedStatus = 'خارج الخدمة';
    if (_selectedStatus == 'maintenance') _selectedStatus = 'يحتاج صيانة';
    
    // Validate values against list
    if (_selectedDepartment != null && !_departments.contains(_selectedDepartment)) {
      _selectedDepartment = null;
    }
    if (_selectedStatus != null && !_statuses.contains(_selectedStatus)) {
      _selectedStatus = null;
    }
    if (_selectedCategory != null && !AppConstants.deviceCategories.contains(_selectedCategory)) {
      _selectedCategory = null;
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
    if (_nameController.text.isEmpty || _selectedCategory == null || _selectedDepartment == null || _selectedStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("يرجى ملء جميع الحقول المطلوبة", textAlign: TextAlign.right), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance.collection('devices').doc(widget.deviceId).update({
        'name': _nameController.text.trim(),
        'category': _selectedCategory,
        'department': _selectedDepartment,
        'location': _locationController.text.trim(),
        'status': _selectedStatus,
        'manufacturer': _manufacturerController.text.trim(),
        'model': _modelController.text.trim(),
        'serial_number': _serialController.text.trim(),
        'manufacture_year': _yearController.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم تحديث بيانات الجهاز بنجاح!", textAlign: TextAlign.right), backgroundColor: Colors.green),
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
        title: const Text("تعديل بيانات الجهاز"),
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
              _buildDropdownField("التصنيف", Icons.category, AppConstants.deviceCategories, _selectedCategory, (val) => setState(() => _selectedCategory = val)),
              _buildDropdownField("القسم", Icons.room_preferences, _departments, _selectedDepartment, (val) => setState(() => _selectedDepartment = val)),
              _buildTextField(_locationController, "الموقع", Icons.location_on),
              _buildDropdownField("الحالة التشغيلية", Icons.power_settings_new, _statuses, _selectedStatus, (val) => setState(() => _selectedStatus = val)),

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
                      child: const Text("حفظ التعديلات", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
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
        items: items.map((String val) => DropdownMenuItem<String>(value: val, child: Text(val))).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
