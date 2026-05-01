import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../auth/login_screen.dart';
import '../users/hospital_users_screen.dart';
import '../profile/maintenance_history_screen.dart';
import '../profile/support_screen.dart';
import '../profile/update_hospital_docs_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';

class HospitalProfileTab extends StatefulWidget {
  const HospitalProfileTab({super.key});

  @override
  State<HospitalProfileTab> createState() => _HospitalProfileTabState();
}

class _HospitalProfileTabState extends State<HospitalProfileTab> {
  bool _isUploadingLogo = false;

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _pickAndUploadLogo() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
      if (result == null || result.files.single.bytes == null) return;

      final bytes = result.files.single.bytes!;
      setState(() => _isUploadingLogo = true);

      final uid = FirebaseAuth.instance.currentUser!.uid;
      final base64Image = base64Encode(bytes);

      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'logo_base64': base64Image,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الشعار بنجاح!', textAlign: TextAlign.right), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء رفع الشعار: $e', textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingLogo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snap.hasData && snap.data!.exists
              ? snap.data!.data() as Map<String, dynamic>
              : <String, dynamic>{};

          final hospitalName = data['hospital_name'] ?? 'المستشفى';
          final address = data['address'] ?? 'غير محدد';
          final phone = data['phone'] ?? 'غير محدد';
          final email = FirebaseAuth.instance.currentUser?.email ?? '';
          final logoUrl = data['logo_url'] as String?;
          final logoBase64 = data['logo_base64'] as String?;

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 120),
            child: Column(
              children: [
                // الهيدر المتدرج وصورة الشعار
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    const SizedBox(height: 235, width: double.infinity),
                    Positioned(
                      top: 0, left: 0, right: 0,
                      child: Container(
                        height: 180,
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF1E3A8A), Color(0xFF5D8BF4)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(40),
                            bottomRight: Radius.circular(40),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 15, offset: const Offset(0, 5))
                              ],
                            ),
                            child: CircleAvatar(
                              radius: 55,
                              backgroundColor: const Color(0xFF1E3A8A).withOpacity(0.1),
                              backgroundImage: logoBase64 != null 
                                  ? MemoryImage(base64Decode(logoBase64))
                                  : (logoUrl != null ? CachedNetworkImageProvider(logoUrl) : null) as ImageProvider?,
                              child: (logoBase64 == null && logoUrl == null) ? const Icon(Icons.maps_home_work_rounded, size: 50, color: Color(0xFF1E3A8A)) : null,
                            ),
                          ),
                          GestureDetector(
                            onTap: _isUploadingLogo ? null : _pickAndUploadLogo,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _isUploadingLogo ? Colors.grey : const Color(0xFF5D8BF4),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 3),
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 6, offset: const Offset(0, 2))
                                ],
                              ),
                              child: _isUploadingLogo
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 5),
                
                // اسم المستشفى والعنوان
                Text(hospitalName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF1E3A8A), letterSpacing: 0.5)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.location_on_rounded, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(address, style: const TextStyle(color: Colors.grey, fontSize: 14, fontWeight: FontWeight.w500)),
                  ],
                ),
                
                const SizedBox(height: 30),

                // بطاقة المعلومات الأساسية
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 8))
                      ],
                      border: Border.all(color: Colors.grey.withOpacity(0.1)),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow(Icons.email_rounded, "البريد الإلكتروني", email, const Color(0xFF8B5CF6)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(color: Colors.grey[200], height: 1),
                        ),
                        _buildInfoRow(Icons.phone_rounded, "رقم الهاتف", phone, const Color(0xFF10B981)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(color: Colors.grey[200], height: 1),
                        ),
                        _buildInfoRow(Icons.location_city_rounded, "المدينة / الموقع", address, const Color(0xFFF59E0B)),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 30),

                // قائمة الإعدادات (Settings Menu)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(right: 10, bottom: 12),
                          child: Text("إدارة الحساب", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                        ),
                        _buildProfileItem(Icons.document_scanner_rounded, "استكمال التوثيق (الوثائق)", () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const UpdateHospitalDocsScreen()));
                        }),
                        _buildProfileItem(Icons.manage_accounts_rounded, "إدارة المستخدمين", () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const HospitalUsersScreen()));
                        }),
                        _buildProfileItem(Icons.history_rounded, "سجل عمليات الصيانة", () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const MaintenanceHistoryScreen()));
                        }),
                        _buildProfileItem(Icons.support_agent_rounded, "الدعم الفني والشكاوى", () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const SupportScreen()));
                        }),

                        const SizedBox(height: 20),
                        
                        _buildProfileItem(Icons.logout_rounded, "تسجيل الخروج", () => _logout(context), isDestructive: true),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color iconColor) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(color: Colors.black87, fontSize: 14, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileItem(IconData icon, String title, VoidCallback onTap, {bool isDestructive = false}) {
    final baseColor = isDestructive ? Colors.redAccent : const Color(0xFF1E3A8A);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDestructive ? Colors.red[50] : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: baseColor, size: 22),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isDestructive ? Colors.red[700] : Colors.black87,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey[400]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}