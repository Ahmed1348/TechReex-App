import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddEmployeeScreen extends StatefulWidget {
  const AddEmployeeScreen({super.key});

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isLoading = false;

  // الإدارة
  String _selectedDept = 'إدارة الامتثال والتوثيق';
  final List<String> _departments = [
    'إدارة الامتثال والتوثيق',
    'الإدارة الهندسية والعمليات',
    'إدارة الجودة وفض النزاعات',
  ];

  // الصلاحيات الدقيقة Micro-Permissions
  final Map<String, bool> _permissions = {
    'verify_hospitals': false,
    'verify_engineers': false,
    'suspend_users': false,
    'monitor_live_requests': false,
    'track_gps': false,
    'manage_active_tasks': false,
    'view_ratings': false,
    'manage_disputes': false,
    'chat_support': false,
  };

  void _applyTemplate(String dept) {
    setState(() {
      _selectedDept = dept;
      // Reset all
      _permissions.forEach((key, _) => _permissions[key] = false);

      if (dept == 'إدارة الامتثال والتوثيق') {
        _permissions['verify_hospitals'] = true;
        _permissions['verify_engineers'] = true;
        _permissions['suspend_users'] = true;
      } else if (dept == 'الإدارة الهندسية والعمليات') {
        _permissions['monitor_live_requests'] = true;
        _permissions['track_gps'] = true;
        _permissions['manage_active_tasks'] = true;
      } else if (dept == 'إدارة الجودة وفض النزاعات') {
        _permissions['view_ratings'] = true;
        _permissions['manage_disputes'] = true;
        _permissions['chat_support'] = true;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _applyTemplate(_selectedDept);
  }

  Future<void> _createEmployee() async {
    if (!_formKey.currentState!.validate()) return;
    
    // تأكد من تحديد صلاحية واحدة على الأقل
    if (!_permissions.values.any((v) => v == true)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يجب تحديد صلاحية واحدة على الأقل للموظف', textAlign: TextAlign.right), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. إنشاء نسخة Firebase مؤقتة لإنشاء الحساب بدون تسجيل خروج المدير
      FirebaseApp tempApp = await Firebase.initializeApp(
        name: 'tempApp_${DateTime.now().millisecondsSinceEpoch}',
        options: Firebase.app().options,
      );

      final tempAuth = FirebaseAuth.instanceFor(app: tempApp);
      
      // 2. إنشاء المستخدم الجديد
      final cred = await tempAuth.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      if (cred.user != null) {
        // 3. إضافة البيانات إلى Firestore في التطبيق الرئيسي
        await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
          'role': 'employee',
          'full_name': _nameController.text.trim(),
          'email': _emailController.text.trim(),
          'phone': _phoneController.text.trim(),
          'department': _selectedDept,
          'job_title': _getJobTitleForDept(_selectedDept),
          'permissions': _permissions,
          'status': 'active',
          'created_at': FieldValue.serverTimestamp(),
          'created_by': FirebaseAuth.instance.currentUser!.uid,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم إنشاء حساب الموظف بنجاح ✅', textAlign: TextAlign.right), backgroundColor: Colors.green),
          );
          Navigator.pop(context);
        }
      }

      // 4. حذف التطبيق المؤقت
      await tempApp.delete();
      
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ: $e', textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getJobTitleForDept(String dept) {
    if (dept == 'إدارة الامتثال والتوثيق') return 'أخصائي توثيق';
    if (dept == 'الإدارة الهندسية والعمليات') return 'منسق عمليات';
    if (dept == 'إدارة الجودة وفض النزاعات') return 'مشرف جودة ودعم';
    return 'موظف';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('إضافة موظف جديد', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("البيانات الأساسية", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                const SizedBox(height: 15),
                _buildTextField(_nameController, "الاسم الكامل للموظف", Icons.person_outline),
                _buildTextField(_emailController, "البريد الإلكتروني", Icons.email_outlined, keyboard: TextInputType.emailAddress),
                _buildTextField(_passwordController, "كلمة المرور المؤقتة", Icons.lock_outline, obscure: true),
                _buildTextField(_phoneController, "رقم الجوال", Icons.phone_outlined, keyboard: TextInputType.phone),
                
                const SizedBox(height: 30),
                const Text("القسم والإدارة (Department)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                const SizedBox(height: 10),
                const Text("تغيير القسم سيقوم بتحديد الصلاحيات الافتراضية تلقائياً", style: TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 15),
                
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedDept,
                      isExpanded: true,
                      icon: const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF1E3A8A)),
                      items: _departments.map((d) => DropdownMenuItem(value: d, child: Text(d, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
                      onChanged: (val) {
                        if (val != null) _applyTemplate(val);
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 30),
                const Text("تخصيص الصلاحيات الدقيقة (Micro-Permissions)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                const SizedBox(height: 5),
                const Text("يمكنك إضافة أو إزالة أي صلاحية يدوياً لهذا الموظف", style: TextStyle(color: Colors.grey, fontSize: 12)),
                const SizedBox(height: 15),

                _buildPermissionSection("الامتثال والتوثيق", [
                  _buildCheckbox('verify_hospitals', "تدقيق وتوثيق المستشفيات"),
                  _buildCheckbox('verify_engineers', "تدقيق وتوثيق المهندسين"),
                  _buildCheckbox('suspend_users', "إيقاف وتجميد الحسابات"),
                ]),

                _buildPermissionSection("العمليات والمتابعة", [
                  _buildCheckbox('monitor_live_requests', "مراقبة الطلبات المباشرة والمفتوحة"),
                  _buildCheckbox('track_gps', "تتبع المهندسين على الخريطة (GPS)"),
                  _buildCheckbox('manage_active_tasks', "إدارة المهام وتوجيهها"),
                ]),

                _buildPermissionSection("الجودة والدعم", [
                  _buildCheckbox('view_ratings', "الاطلاع على تقييمات المنصة"),
                  _buildCheckbox('manage_disputes', "حل النزاعات والشكاوى"),
                  _buildCheckbox('chat_support', "التواصل والدعم الفني"),
                ]),

                const SizedBox(height: 40),
                _isLoading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)))
                    : ElevatedButton.icon(
                        onPressed: _createEmployee,
                        icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
                        label: const Text("إنشاء الحساب", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E3A8A),
                          minimumSize: const Size(double.infinity, 55),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                      ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint, IconData icon, {bool obscure = false, TextInputType keyboard = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        validator: (v) => v!.isEmpty ? 'هذا الحقل مطلوب' : null,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: const Color(0xFF1E3A8A)),
          filled: true,
          fillColor: Colors.grey[100],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
        ),
      ),
    );
  }

  Widget _buildPermissionSection(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(15), topRight: Radius.circular(15)),
            ),
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildCheckbox(String key, String title) {
    return CheckboxListTile(
      value: _permissions[key],
      title: Text(title, style: const TextStyle(fontSize: 14)),
      activeColor: const Color(0xFF1E3A8A),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      onChanged: (val) {
        setState(() => _permissions[key] = val ?? false);
      },
    );
  }
}
