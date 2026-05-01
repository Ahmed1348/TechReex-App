import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String initialAccountType;

  const ForgotPasswordScreen({super.key, required this.initialAccountType});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _phoneController = TextEditingController();
  late String _accountType;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _accountType = widget.initialAccountType;
  }

  Future<void> _resetPassword() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الرجاء إدخال رقم الهاتف', textAlign: TextAlign.right)));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. البحث في قاعدة البيانات عن الرقم المحدد
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('phone', isEqualTo: phone)
          .get();

      if (usersSnapshot.docs.isEmpty) {
        _showError("رقم الهاتف هذا غير مسجل لدينا");
        return;
      }

      // 2. تصفية الحساب بناءً على نوع الحساب المختار لتجنب التكرار
      var matchingDocs = usersSnapshot.docs.where((doc) {
        String role = doc.data()['role'] ?? '';
        if (_accountType == 'requester') {
          return ['hospital', 'hospital_manager', 'device_user'].contains(role);
        } else {
          return ['engineer', 'company', 'internal_engineer'].contains(role);
        }
      }).toList();

      if (matchingDocs.isEmpty) {
        _showError("لا يوجد حساب ${_accountType == 'requester' ? 'طالب خدمة' : 'مقدم خدمة'} مرتبط بهذا الرقم");
        return;
      }

      // 3. استخراج البريد الإلكتروني
      final userData = matchingDocs.first.data();
      final email = userData['email'] ?? '';

      if (email.isEmpty) {
        _showError("حدث خطأ: لا يوجد بريد إلكتروني مرتبط بهذا الحساب");
        return;
      }

      // 4. إرسال رابط إعادة تعيين كلمة المرور
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      if (mounted) {
        // إظهار رسالة نجاح والعودة
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تم الإرسال بنجاح', textAlign: TextAlign.right, style: TextStyle(color: Colors.green)),
            content: const Text(
              'تم إرسال رابط آمن لإعادة تعيين كلمة المرور إلى البريد الإلكتروني المرتبط بحسابك.\n\nيرجى التحقق من صندوق الوارد (أو مجلد الرسائل المزعجة Spam).',
              textAlign: TextAlign.right,
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context); // العودة لشاشة الدخول
                },
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      _showError("حدث خطأ أثناء إرسال الرابط: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg, textAlign: TextAlign.right), backgroundColor: Colors.red));
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('نسيت كلمة المرور'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF1E3A8A),
        elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_reset_rounded, size: 80, color: Color(0xFF5D8BF4)),
              const SizedBox(height: 20),
              const Text(
                "استعادة كلمة المرور",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
              ),
              const SizedBox(height: 10),
              Text(
                "أدخل رقم هاتفك ونوع حسابك، وسنقوم بإرسال رابط إعادة تعيين كلمة المرور إلى البريد الإلكتروني المرتبط به.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
              const SizedBox(height: 30),

              // نوع الحساب (مهم جداً لفصل الحسابات التي تستخدم نفس الرقم)
              Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _accountType = 'requester'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _accountType == 'requester' ? const Color(0xFF1E3A8A) : Colors.grey[200],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.local_hospital, color: _accountType == 'requester' ? Colors.white : Colors.grey),
                              const SizedBox(height: 5),
                              Text("طالب خدمة", style: TextStyle(color: _accountType == 'requester' ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _accountType = 'provider'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _accountType == 'provider' ? const Color(0xFF1E3A8A) : Colors.grey[200],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.engineering, color: _accountType == 'provider' ? Colors.white : Colors.grey),
                              const SizedBox(height: 5),
                              Text("مقدم خدمة", style: TextStyle(color: _accountType == 'provider' ? Colors.white : Colors.black87, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
                child: TextField(
                  controller: _phoneController,
                  textAlign: TextAlign.right,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    hintText: "رقم الهاتف",
                    prefixIcon: Icon(Icons.phone_android, color: Color(0xFF5D8BF4)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(17),
                  ),
                ),
              ),
              const SizedBox(height: 40),

              _isLoading 
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _resetPassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5D8BF4),
                      minimumSize: const Size(double.infinity, 55),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    child: const Text("إرسال رابط إعادة التعيين", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
