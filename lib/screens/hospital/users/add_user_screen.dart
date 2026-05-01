import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddUserScreen extends StatefulWidget {
  const AddUserScreen({super.key});

  @override
  State<AddUserScreen> createState() => _AddUserScreenState();
}

class _AddUserScreenState extends State<AddUserScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  
  bool _isLoading = false;
  String _selectedRole = 'device_user'; // أو 'internal_engineer'
  String? _selectedDepartment;

  final List<String> _departments = [
    'قسم الطوارئ',
    'وحدة العناية المركزة',
    'العمليات',
    'الأشعة',
    'المختبر',
    'العيادات الخارجية',
    'أخرى'
  ];

  Future<void> _createUser() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRole == 'device_user' && _selectedDepartment == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("يرجى اختيار القسم لمقني الجهاز", textAlign: TextAlign.right), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);

    FirebaseApp? tempApp;
    try {
      final currentAdminId = FirebaseAuth.instance.currentUser!.uid;
      
      // جلب اسم المستشفى
      final adminDoc = await FirebaseFirestore.instance.collection('users').doc(currentAdminId).get();
      final hospitalName = adminDoc.data()?['hospital_name'] ?? 'مستشفى غير معروف';

      // 1. إنشاء تطبيق Firebase ثانوي لإنشاء المستخدم دون تسجيل خروج المدير
      tempApp = await Firebase.initializeApp(
        name: 'SecondaryAppTemp',
        options: Firebase.app().options,
      );

      final secondaryAuth = FirebaseAuth.instanceFor(app: tempApp);
      final userCredential = await secondaryAuth.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final newUserId = userCredential.user!.uid;

      // 2. حفظ بيانات المستخدم الفرعي في قاعدة البيانات
      await FirebaseFirestore.instance.collection('users').doc(newUserId).set({
        'uid': newUserId,
        'full_name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'role': _selectedRole,
        'department': _selectedRole == 'device_user' ? _selectedDepartment : null,
        'parent_hospital_id': currentAdminId,
        'hospital_name': hospitalName,
        'status': 'active', // مفعل تلقائيا
        'created_at': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم إضافة المستخدم بنجاح!", textAlign: TextAlign.right), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("خطأ: ${e.toString()}", textAlign: TextAlign.right), backgroundColor: Colors.red),
      );
    } finally {
      if (tempApp != null) {
        await tempApp.delete();
      }
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("إضافة مستخدم جديد"),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTextField(_nameController, "اسم المستخدم", Icons.person),
                _buildTextField(_emailController, "البريد الإلكتروني", Icons.email, isEmail: true),
                _buildTextField(_passwordController, "كلمة المرور", Icons.lock, isPassword: true),
                
                const SizedBox(height: 15),
                DropdownButtonFormField<String>(
                  value: _selectedRole,
                  decoration: InputDecoration(
                    labelText: "دور المستخدم",
                    prefixIcon: const Icon(Icons.manage_accounts, color: Color(0xFF1E3A8A)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'device_user', child: Text("مستخدم جهاز (فني / ممرض / طبيب)")),
                    DropdownMenuItem(value: 'internal_engineer', child: Text("مهندس داخلي")),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedRole = val);
                  },
                ),

                if (_selectedRole == 'device_user') ...[
                  const SizedBox(height: 15),
                  DropdownButtonFormField<String>(
                    value: _selectedDepartment,
                    decoration: InputDecoration(
                      labelText: "القسم",
                      prefixIcon: const Icon(Icons.meeting_room, color: Color(0xFF1E3A8A)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _departments.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                    onChanged: (val) => setState(() => _selectedDepartment = val),
                  ),
                ],

                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : ElevatedButton(
                          onPressed: _createUser,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("إنشاء الحساب", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isEmail = false, bool isPassword = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword,
        keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF1E3A8A)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: (value) => value == null || value.isEmpty ? "هذا الحقل مطلوب" : null,
      ),
    );
  }
}
