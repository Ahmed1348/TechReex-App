import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../utils/constants.dart';

class UpdateServicesScreen extends StatefulWidget {
  const UpdateServicesScreen({super.key});

  @override
  State<UpdateServicesScreen> createState() => _UpdateServicesScreenState();
}

class _UpdateServicesScreenState extends State<UpdateServicesScreen> {
  bool _isLoading = true;
  bool _isSaving = false;

  // Selected Data
  List<String> _selectedServices = [];
  List<String> _selectedCategories = [];

  // Available Services
  final List<String> _availableServices = [
    'صيانة وإصلاح',
    'فحص ومعايرة',
    'تركيب وتجهيز',
    'بيع أجهزة طبية',
  ];

  final List<String> _availableCategories = AppConstants.deviceCategories;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _selectedServices = List<String>.from(data['services'] ?? []);
          _selectedCategories = List<String>.from(data['device_categories'] ?? []);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خطأ في تحميل البيانات')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveData() async {
    if (_selectedServices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى اختيار خدمة واحدة على الأقل', textAlign: TextAlign.right), backgroundColor: Colors.red));
      return;
    }
    if (_selectedCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يرجى اختيار تخصص جهاز واحد على الأقل', textAlign: TextAlign.right), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'services': _selectedServices,
        'device_categories': _selectedCategories,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الخدمات والتخصصات بنجاح ✅', textAlign: TextAlign.right), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ في الحفظ: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _toggleService(String service) {
    setState(() {
      if (_selectedServices.contains(service)) {
        _selectedServices.remove(service);
      } else {
        _selectedServices.add(service);
      }
    });
  }

  void _toggleCategory(String category) {
    setState(() {
      if (_selectedCategories.contains(category)) {
        _selectedCategories.remove(category);
      } else {
        _selectedCategories.add(category);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('مجالات العمل والخدمات', style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF5D8BF4)))
          : Directionality(
              textDirection: TextDirection.rtl,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("إعدادات المطابقة", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                  const SizedBox(height: 5),
                  const Text(
                    "هذه الاختيارات تحدد نوع طلبات الصيانة التي ستصلك. اختر الخدمات وتخصصات الأجهزة بدقة لضمان وصول الطلبات المناسبة لك.",
                    textAlign: TextAlign.right,
                    style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 30),

                  const Text("1. أنواع الخدمات المقدمة (يمكنك اختيار أكثر من خدمة)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 15),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.start,
                    children: _availableServices.map((service) {
                      final isSelected = _selectedServices.contains(service);
                      return ChoiceChip(
                        label: Text(service, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                        selected: isSelected,
                        onSelected: (_) => _toggleService(service),
                        selectedColor: const Color(0xFF5D8BF4),
                        backgroundColor: Colors.grey[100],
                        checkmarkColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 40),

                  const Text("2. تخصصات الأجهزة (يمكنك اختيار أكثر من تخصص)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 15),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.start,
                    children: _availableCategories.map((category) {
                      final isSelected = _selectedCategories.contains(category);
                      return ChoiceChip(
                        label: Text(category, style: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                        selected: isSelected,
                        onSelected: (_) => _toggleCategory(category),
                        selectedColor: const Color(0xFF1E3A8A),
                        backgroundColor: Colors.grey[100],
                        checkmarkColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 50),

                  _isSaving
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
                      : Container(
                          decoration: BoxDecoration(
                            boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5))],
                          ),
                          child: ElevatedButton(
                            onPressed: _saveData,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E3A8A),
                              minimumSize: const Size(double.infinity, 55),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                            child: const Text("حفظ تحديثات المطابقة", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          ),
                        ),
                ],
              ),
            ),
          ),
    );
  }
}
