import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../auth/login_screen.dart';

class PendingApprovalScreen extends StatelessWidget {
  final String role; // 'hospital' or 'engineer'
  const PendingApprovalScreen({super.key, required this.role});

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHospital = role == 'hospital';
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // أيقونة الانتظار
              Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.orange[200]!, width: 3),
                ),
                child: const Icon(Icons.hourglass_top_rounded, size: 65, color: Colors.orange),
              ),
              const SizedBox(height: 30),

              const Text(
                "طلبك قيد المراجعة",
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
                ),
                child: Column(
                  children: [
                    Text(
                      isHospital
                          ? "تم استلام طلب تسجيل مستشفاك بنجاح.\nفريق الإدارة سيقوم بمراجعة بياناتك والترخيص المُرفق، وسيتم إشعارك عند الموافقة."
                          : "تم استلام طلبك للانضمام كمهندس صيانة.\nسيتحقق فريق الإدارة من شهادتك وتخصصك، وسيتم إشعارك بقرار القبول.",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: Colors.grey[700], height: 1.7),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 10),
                    _infoRow(Icons.timer_outlined, "مدة المراجعة المتوقعة: 24-48 ساعة"),
                    const SizedBox(height: 8),
                    _infoRow(Icons.email_outlined, "سيتم إبلاغك عبر البريد الإلكتروني"),
                    const SizedBox(height: 8),
                    _infoRow(Icons.support_agent_rounded, "للاستفسار: تواصل مع الدعم الفني"),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              OutlinedButton.icon(
                onPressed: () => _logout(context),
                icon: const Icon(Icons.logout_rounded, color: Color(0xFF1E3A8A)),
                label: const Text("العودة لتسجيل الدخول", style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF1E3A8A)),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(text, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, color: Colors.grey[600])),
        const SizedBox(width: 8),
        Icon(icon, size: 18, color: Colors.orange),
      ],
    );
  }
}
