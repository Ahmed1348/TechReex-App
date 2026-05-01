import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart'; 
import 'hospital_signup_screen.dart'; 
import 'engineer_signup_screen.dart';
import 'pending_approval_screen.dart';
import '../admin/admin_main_screen.dart';
import '../admin/admin_secret_signup_screen.dart';
import '../engineer/engineer_main_screen.dart';
import '../hospital/hospital_main_screen.dart';
import '../sub_roles/device_user/device_user_main_screen.dart';
import '../sub_roles/internal_engineer/internal_engineer_main_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'forgot_password_screen.dart';
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifierController = TextEditingController(); // Accepts Email or Phone
  final _passwordController = TextEditingController();
  
  bool _obscurePassword = true;
  bool _isLoading = false;
  String _selectedAccountType = 'requester'; // 'requester' (طالب خدمة) or 'provider' (مقدم خدمة)

  @override
  void initState() {
    super.initState();
    _loadSavedPhone();
  }

  Future<void> _loadSavedPhone() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPhone = prefs.getString('saved_phone');
    if (savedPhone != null && savedPhone.isNotEmpty) {
      setState(() {
        _identifierController.text = savedPhone;
      });
    }
  }

  // --- دالة تسجيل الدخول مع Firebase ---
  Future<void> _handleLogin() async {
    ScaffoldMessenger.of(context).clearSnackBars(); // مسح الإشعارات القديمة لتظهر الجديدة فوراً

    final identifier = _identifierController.text.trim();
    final password = _passwordController.text.trim();

    if (identifier.isEmpty || password.isEmpty) {
      _showMsg("يرجى ملء جميع الحقول", Colors.orange);
      return;
    }

    // فحص محلي سريع (بدون إنترنت) لسرعة الاستجابة
    if (password.length < 6) {
      _showMsg("كلمة المرور غير صحيحة (قصيرة جداً)", Colors.red);
      return;
    }

    if (!identifier.contains('@') && identifier.length < 8) {
      _showMsg("رقم الهاتف غير صالح", Colors.red);
      return;
    }

    setState(() => _isLoading = true);

    try {
      String emailToUse = '';
      Map<String, dynamic>? preFetchedUserData; // متغير لحفظ البيانات وتجنب جلبها مرتين

      // فحص ما إذا كان المدخل بريد إلكتروني أم رقم هاتف
      if (identifier.contains('@')) {
        // المدخل هو بريد إلكتروني
        final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
        if (!emailRegex.hasMatch(identifier)) {
          _showMsg("يرجى إدخال بريد إلكتروني صحيح", Colors.red);
          if (mounted) setState(() => _isLoading = false);
          return;
        }
        emailToUse = identifier;
      } else {
        // المدخل هو رقم هاتف، نقوم بالبحث عنه في قاعدة البيانات
        // إضافة limit(2) لتقليل حجم البيانات المسترجعة بدلاً من جلب كل من لديهم هذا الرقم
        final usersSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where('phone', isEqualTo: identifier)
            .limit(2) 
            .get();

        if (usersSnapshot.docs.isEmpty) {
          _showMsg("رقم الهاتف هذا غير مسجل لدينا", Colors.red);
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        // Filter the results based on selected account type to handle phone number collisions
        var matchingDocs = usersSnapshot.docs.where((doc) {
           String role = doc.data()['role'] ?? '';
           if (_selectedAccountType == 'requester') {
             return ['hospital', 'hospital_manager', 'device_user', 'admin', 'employee'].contains(role);
           } else {
             return ['engineer', 'company', 'internal_engineer'].contains(role);
           }
        }).toList();

        if (matchingDocs.isEmpty) {
          _showMsg("لا يوجد حساب مرتبط بهذا الرقم في هذا القسم", Colors.red);
          if (mounted) setState(() => _isLoading = false);
          return;
        }

        final userData = matchingDocs.first.data();
        preFetchedUserData = userData as Map<String, dynamic>; // حفظ البيانات لاستخدامها لاحقاً
        emailToUse = preFetchedUserData['email'] ?? '';

        if (emailToUse.isEmpty) {
          _showMsg("حدث خطأ: لا يوجد بريد إلكتروني مرتبط بهذا الحساب", Colors.red);
          if (mounted) setState(() => _isLoading = false);
          return;
        }
      }

      // 2. محاولة تسجيل الدخول باستخدام البريد المستخرج (أو المدخل)
      final userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailToUse,
        password: _passwordController.text.trim(),
      );

      final user = userCredential.user;

      if (user != null) {
        // 2. تجنب الاتصال بالإنترنت مرة أخرى إذا كنا قد جلبنا بيانات المستخدم عبر رقم الهاتف
        Map<String, dynamic> finalUserData = {};
        
        if (preFetchedUserData != null) {
          finalUserData = preFetchedUserData;
        } else {
          final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
          if (userDoc.exists) {
            finalUserData = userDoc.data() as Map<String, dynamic>;
          } else {
            await FirebaseAuth.instance.signOut();
            _showMsg("بيانات الحساب غير موجودة في قاعدة البيانات", Colors.red);
            if (mounted) setState(() => _isLoading = false);
            return;
          }
        }

        String role = finalUserData['role'] ?? '';

        if (role == 'engineer') {
          // حفظ رقم الهاتف للمرات القادمة عند نجاح الدخول
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('saved_phone', identifier);

          // 3. فحص الحالة إذا كان الحساب "قيد الانتظار"
          String status = finalUserData['status'] ?? 'pending';
          if (status == 'pending') {
            await FirebaseAuth.instance.signOut(); // تسجيل خروج فوراً
            _showMsg("عذراً، حسابك لا يزال قيد مراجعة المشرف", Colors.orange);
            if (mounted) setState(() => _isLoading = false);
            return;
          }
            
            _showMsg("مرحباً بك أيها المهندس", Colors.green);
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const EngineerMainScreen()),
              );
            }
        } else if (role == 'hospital' || role == 'hospital_manager') {
          // فحص حالة المستشفى - إذا معلق لا يسمح بالدخول
          String status = finalUserData['status'] ?? 'pending';
          if (status == 'pending') {
            await FirebaseAuth.instance.signOut();
            _showMsg("حسابك لا يزال قيد مراجعة الإدارة. يرجى الانتظار.", Colors.orange);
            if (mounted) setState(() => _isLoading = false);
            return;
          }
          if (status == 'suspended') {
            await FirebaseAuth.instance.signOut();
            _showMsg("تم تعليق حسابك. تواصل مع الإدارة للمزيد من المعلومات.", Colors.red);
            if (mounted) setState(() => _isLoading = false);
            return;
          }
            
            // حفظ رقم الهاتف للمستشفى أيضاً
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('saved_phone', identifier);

            _showMsg("مرحباً بك في لوحة تحكم المستشفى", Colors.blue);
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const HospitalMainScreen()),
              );
            }
          } else if (role == 'device_user') {
            _showMsg("مرحباً بك، مستخدم الجهاز", Colors.blue);
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const DeviceUserMainScreen()),
              );
            }
          } else if (role == 'internal_engineer') {
            _showMsg("مرحباً بك، المهندس الداخلي", Colors.blue);
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const InternalEngineerMainScreen()),
              );
            }
          } else if (role == 'admin' || role == 'employee') {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('saved_phone', identifier);
            
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const AdminMainScreen()),
              );
            }
        } else {
           _showMsg("حساب غير مسجل أو دور غير محدد", Colors.red);
        }
      }
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found') {
        _showMsg("لا يوجد حساب مسجل بهذه البيانات", Colors.red);
      } else if (error.code == 'wrong-password') {
        _showMsg("كلمة المرور خاطئة، يرجى المحاولة مرة أخرى", Colors.red);
      } else {
        _showMsg("البيانات المدخلة غير صحيحة", Colors.red);
      }
    } catch (e) {
      _showMsg("حدث خطأ: $e", Colors.red);
      print("Login Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMsg(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg, textAlign: TextAlign.right), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30.0),
          child: Column(
            children: [
              const SizedBox(height: 80),
              GestureDetector(
                onLongPress: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const AdminSecretSignupScreen()),
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 50,
                      height: 50,
                      child: CustomPaint(
                        painter: _WavyLogoPainter(),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Text(
                      "TechReex",
                      style: GoogleFonts.montserratAlternates(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              
              // Account Type Selection
              Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedAccountType = 'requester'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _selectedAccountType == 'requester' ? const Color(0xFF5D8BF4) : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF5D8BF4), width: 1.5),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.local_hospital_rounded,
                                size: 22,
                                color: _selectedAccountType == 'requester' ? Colors.white : const Color(0xFF5D8BF4),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "طالب خدمة",
                                style: TextStyle(
                                  color: _selectedAccountType == 'requester' ? Colors.white : const Color(0xFF5D8BF4),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedAccountType = 'provider'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _selectedAccountType == 'provider' ? const Color(0xFF5D8BF4) : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF5D8BF4), width: 1.5),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.engineering_rounded,
                                size: 22,
                                color: _selectedAccountType == 'provider' ? Colors.white : const Color(0xFF5D8BF4),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "مقدم خدمة",
                                style: TextStyle(
                                  color: _selectedAccountType == 'provider' ? Colors.white : const Color(0xFF5D8BF4),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _buildInputField(_identifierController, "رقم الهاتف أو البريد الإلكتروني", Icons.person_outline),
              const SizedBox(height: 20),
              
              _buildPasswordField(),
              
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ForgotPasswordScreen(initialAccountType: _selectedAccountType),
                      ),
                    );
                  },
                  child: const Text("نسيت كلمة المرور؟", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.w600)),
                ),
              ),

              const SizedBox(height: 20),

              _isLoading 
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _handleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5D8BF4),
                      minimumSize: const Size(double.infinity, 55),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    child: const Text("تسجيل الدخول", style: TextStyle(color: Colors.white, fontSize: 18)),
                  ),



              const SizedBox(height: 40),

              TextButton(
                onPressed: () => _showSignUpOptions(context),
                child: const Text(
                  "إنشاء حساب جديد",
                  style: TextStyle(color: Color(0xFF5D8BF4), fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField() {
    return Container(
      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(15)),
      child: TextField(
        controller: _passwordController,
        obscureText: _obscurePassword,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          hintText: "كلمة المرور",
          prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF5D8BF4)),
          suffixIcon: IconButton(
            icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(17),
        ),
      ),
    );
  }

  Widget _buildInputField(TextEditingController controller, String hint, IconData icon) {
    return Container(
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



  void _showSignUpOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            const Text("اختر نوع الحساب", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
            const SizedBox(height: 25),
            _typeListTile(Icons.engineering_outlined, "مقدم خدمة (مهندس)", () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (context) => const EngineerSignupScreen()));
            }),
            _typeListTile(Icons.local_hospital_outlined, "طالب خدمة (مستشفى)", () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (context) => const HospitalSignupScreen()));
            }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _typeListTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: const Color(0xFF5D8BF4), size: 30),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.arrow_back_ios_new, size: 16, color: Colors.grey),
      onTap: onTap,
    );
  }
}

class _WavyLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final colors = [
      Colors.orange,
      Colors.blue,
      Colors.purple,
      Colors.green,
    ];

    double startX = size.width;
    double startY = size.height * 0.8;
    double endX = 0;
    double endY = size.height * 0.2;

    for (int i = 0; i < 4; i++) {
      final paint = Paint()
        ..color = colors[i].withOpacity(0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      final path = Path();
      path.moveTo(startX, startY - (i * 4));

      double offset1 = (i * 6.0);
      double offset2 = (i * -4.0);

      path.cubicTo(
        size.width * 0.6 + offset1, startY + offset2,
        size.width * 0.4 - offset1, endY + offset2,
        endX, endY + (i * 5)
      );

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}