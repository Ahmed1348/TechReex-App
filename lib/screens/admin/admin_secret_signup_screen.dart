import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_main_screen.dart';

class AdminSecretSignupScreen extends StatefulWidget {
  const AdminSecretSignupScreen({super.key});

  @override
  State<AdminSecretSignupScreen> createState() => _AdminSecretSignupScreenState();
}

class _AdminSecretSignupScreenState extends State<AdminSecretSignupScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passcodeController = TextEditingController(); 
  
  bool _isLoading = false;

  Future<void> _handleAdminSignUp() async {
    // كود الحماية لعدم السماح لأي شخص بإنشاء أدمن
    if (_passcodeController.text != 'TEZ-2026') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("رمز الدخول السري خاطئ!", textAlign: TextAlign.right), backgroundColor: Colors.red),
      );
      return;
    }

    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim()
      );

      if (cred.user != null) {
        await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
          'role': 'admin',
          'email': _emailController.text.trim(),
          'created_at': FieldValue.serverTimestamp(),
        });
        
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const AdminMainScreen()),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("تهيئة نظام مشرف", style: TextStyle(color: Color(0xFF1E3A8A))), 
        backgroundColor: Colors.white, 
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          children: [
            const Icon(Icons.security, size: 80, color: Colors.redAccent),
            const SizedBox(height: 30),
            
            _buildField(_passcodeController, "كود التهيئة السري (للإدارة فقط)", obscure: true),
            const SizedBox(height: 15),
            
            _buildField(_emailController, "البريد الإلكتروني الخاص بالمشرف"),
            const SizedBox(height: 15),
            
            _buildField(_passwordController, "كلمة المرور", obscure: true),
            const SizedBox(height: 40),
            
            _isLoading 
              ? const CircularProgressIndicator() 
              : ElevatedButton(
                  onPressed: _handleAdminSignUp,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    minimumSize: const Size(double.infinity, 55),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  child: const Text("تفعيل وتسجيل دخول", style: TextStyle(color: Colors.white, fontSize: 18)),
                )
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController controller, String hint, {bool obscure = false}) {
    return Container(
      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(15)),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          hintText: hint,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(17),
        ),
      ),
    );
  }
}
