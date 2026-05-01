import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../engineer/engineer_main_screen.dart';
import 'auth_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/notification_service.dart';
import 'terms_and_conditions_screen.dart';

class EngineerSignupScreen extends StatefulWidget {
  const EngineerSignupScreen({super.key});

  @override
  State<EngineerSignupScreen> createState() => _EngineerSignupScreenState();
}

class _EngineerSignupScreenState extends State<EngineerSignupScreen> {
  final _firstNameController = TextEditingController();
  final _secondNameController = TextEditingController();
  final _thirdNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  
  final _phoneController = TextEditingController();
  final _licenseController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  
  String _accountType = 'engineer'; // 'engineer' or 'company'

  // دالة التسجيل باستخدام Firebase
  Future<void> _handleRegister() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty || _confirmPasswordController.text.isEmpty || 
        _firstNameController.text.isEmpty || _secondNameController.text.isEmpty || 
        _thirdNameController.text.isEmpty || _lastNameController.text.isEmpty || 
        _phoneController.text.isEmpty) {
      _showMsg("يرجى ملء كافة الحقول الأساسية", Colors.orange);
      return;
    }

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(_emailController.text.trim())) {
      _showMsg("يرجى إدخال بريد إلكتروني صحيح (مثال: name@domain.com)", Colors.red);
      return;
    }
    
    if (!_acceptedTerms) {
      _showMsg("يجب الموافقة على الشروط والأحكام لإتمام التسجيل", Colors.red);
      return;
    }
    
    if (_passwordController.text != _confirmPasswordController.text) {
      _showMsg("كلمتي المرور غير متطابقتين", Colors.red);
      return;
    }
    
    // إزالة الشرط الإجباري لرفع الملف

    setState(() => _isLoading = true);

    try {
      // 1. إنشاء الحساب
      final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      if (userCredential.user != null) {
        // حفظ بيانات المهندس في Firestore
        String fullName = '${_firstNameController.text.trim()} ${_secondNameController.text.trim()} ${_thirdNameController.text.trim()} ${_lastNameController.text.trim()}';
        
        await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
          'role': 'engineer',
          'account_type': _accountType, // مهندس مستقل أو شركة
          'first_name': _firstNameController.text.trim(),
          'second_name': _secondNameController.text.trim(),
          'third_name': _thirdNameController.text.trim(),
          'last_name': _lastNameController.text.trim(),
          'fourth_name': '', // Admin can add this later
          'full_name': fullName,
          'bio': '', // Default empty
          'phone': _phoneController.text.trim(),
          'email': _emailController.text.trim(),
          'status': 'incomplete',
          'services': [], // سيتم إضافتها من الملف الشخصي
          'device_categories': [], // سيتم إضافتها من الملف الشخصي
          'created_at': FieldValue.serverTimestamp(),
        });
        
        // حفظ رقم الهاتف للمرات القادمة
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('saved_phone', _phoneController.text.trim());

        // إشعار للإدارة
        await NotificationService.sendAdminNotification(
          title: "تسجيل مهندس جديد",
          body: "قام المهندس $fullName بتسجيل حساب جديد وينتظر التوثيق.",
          type: "new_user",
          referenceId: userCredential.user!.uid,
        );

        _showMsg("تم إنشاء الحساب بنجاح! سيتم توجيهك الآن.", Colors.green);
        if (mounted) {
           Navigator.pushAndRemoveUntil(
             context,
             MaterialPageRoute(builder: (context) => const AuthGate()),
             (route) => false,
           );
        }
      }
    } on FirebaseAuthException catch (e) {
      _showMsg("خطأ: ${e.message}", Colors.red);
    } catch (e) {
      _showMsg("حدث خطأ: $e", Colors.red);
      print("Signup Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMsg(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg, textAlign: TextAlign.right), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("إنشاء حساب جديد", style: TextStyle(color: Color(0xFF1E3A8A))),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios, color: Colors.black), onPressed: () => Navigator.pop(context)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 25),
        child: Column(
          children: [
            const SizedBox(height: 20),
            
            // اختيار نوع الحساب
            const Text("نوع الحساب", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A), fontSize: 16)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _accountType = 'company'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _accountType == 'company' ? const Color(0xFF5D8BF4) : Colors.grey[100],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _accountType == 'company' ? const Color(0xFF5D8BF4) : Colors.transparent)
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.business, color: _accountType == 'company' ? Colors.white : Colors.grey),
                          const SizedBox(height: 5),
                          Text("شركة طبية", style: TextStyle(color: _accountType == 'company' ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _accountType = 'engineer'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _accountType == 'engineer' ? const Color(0xFF5D8BF4) : Colors.grey[100],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _accountType == 'engineer' ? const Color(0xFF5D8BF4) : Colors.transparent)
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.person, color: _accountType == 'engineer' ? Colors.white : Colors.grey),
                          const SizedBox(height: 5),
                          Text("مهندس مستقل", style: TextStyle(color: _accountType == 'engineer' ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),

            Row(
              children: [
                Expanded(child: _buildField(_firstNameController, "الاسم الأول", Icons.person_outline)),
                const SizedBox(width: 10),
                Expanded(child: _buildField(_secondNameController, "الاسم الثاني", Icons.person_outline)),
              ],
            ),
            Row(
              children: [
                Expanded(child: _buildField(_thirdNameController, "الاسم الثالث", Icons.person_outline)),
                const SizedBox(width: 10),
                Expanded(child: _buildField(_lastNameController, "اللقب", Icons.person_outline)),
              ],
            ),

            _buildField(_phoneController, "رقم الهاتف", Icons.phone_android_outlined),
            _buildField(_emailController, "البريد الإلكتروني", Icons.alternate_email),
            
            Container(
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(15)),
              child: TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  hintText: "كلمة المرور",
                  prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF5D8BF4)),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(17),
                ),
              ),
            ),
            
            Container(
              margin: const EdgeInsets.only(bottom: 15),
              decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(15)),
              child: TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  hintText: "تأكيد كلمة المرور",
                  prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF5D8BF4)),
                  suffixIcon: IconButton(
                    icon: Icon(_obscureConfirmPassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.all(17),
                ),
              ),
            ),

            // مربع الشروط والأحكام
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const TermsAndConditionsScreen()),
                    );
                  },
                  child: const Text(
                    "الشروط والأحكام",
                    style: TextStyle(
                      color: Color(0xFF5D8BF4),
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                const Text(" قرأت وأوافق على", style: TextStyle(color: Colors.black87)),
                Checkbox(
                  value: _acceptedTerms,
                  activeColor: const Color(0xFF5D8BF4),
                  onChanged: (value) {
                    setState(() {
                      _acceptedTerms = value ?? false;
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 20),

            _isLoading 
              ? const CircularProgressIndicator()
              : ElevatedButton(
                  onPressed: _handleRegister,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5D8BF4),
                    minimumSize: const Size(double.infinity, 55),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  child: const Text("إنشاء الحساب", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController controller, String hint, IconData icon) {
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
}