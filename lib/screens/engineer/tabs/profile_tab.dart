import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import '../../auth/login_screen.dart';
import '../profile/update_identity_screen.dart';
import '../profile/engineer_history_screen.dart';
import '../profile/update_services_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _isUploadingImage = false;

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

  Future<void> _pickAndUploadImage() async {
    try {
      final result = await FilePicker.pickFiles(type: FileType.image, withData: true);
      if (result == null || result.files.single.bytes == null) return;

      final bytes = result.files.single.bytes!;



      setState(() => _isUploadingImage = true);

      final uid = FirebaseAuth.instance.currentUser!.uid;
      final base64Image = base64Encode(bytes);

      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'profile_image_base64': base64Image,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث الصورة الشخصية بنجاح!', textAlign: TextAlign.right), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء رفع الصورة: $e', textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }



  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: StreamBuilder<DocumentSnapshot>(
        // StreamBuilder بدلاً من FutureBuilder لتحديث الصورة فورياً بعد الرفع
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snap.hasData && snap.data!.exists
              ? snap.data!.data() as Map<String, dynamic>
              : <String, dynamic>{};

          final name = data['full_name'] ?? 'المهندس';
          final deviceCategories = (data['device_categories'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
          final mainSpecialization = deviceCategories.isNotEmpty ? deviceCategories.first : 'لم يتم تحديد تخصص';
          final phone = data['phone'] ?? 'غير محدد';
          final email = FirebaseAuth.instance.currentUser?.email ?? '';
          final rating = (data['rating'] ?? 0.0).toStringAsFixed(1);
          final imageBase64 = data['profile_image_base64'] as String?;
          final services = (data['services'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

          return Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 120),
              child: Column(
                children: [
                  // رأس البروفايل بتدرج لوني فاخر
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
                                backgroundImage: imageBase64 != null
                                    ? MemoryImage(base64Decode(imageBase64))
                                    : null,
                                child: imageBase64 == null
                                    ? const Icon(Icons.person, size: 50, color: Color(0xFF1E3A8A))
                                    : null,
                              ),
                            ),
                            GestureDetector(
                              onTap: _isUploadingImage ? null : _pickAndUploadImage,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: _isUploadingImage ? Colors.grey : const Color(0xFF5D8BF4),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 3),
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 6, offset: const Offset(0, 2))
                                  ],
                                ),
                                child: _isUploadingImage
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

                  Text(
                    "م. $name", 
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF1E3A8A), letterSpacing: 0.5)
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5D8BF4).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(mainSpecialization, style: const TextStyle(color: Color(0xFF1E3A8A), fontSize: 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                  ),
                  if (deviceCategories.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text("+${deviceCategories.length - 1} تخصص إضافي", style: const TextStyle(color: Colors.grey, fontSize: 11)),
                    ),
                  if (services.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, left: 20, right: 20),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: services.map((skill) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(skill, style: const TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold)),
                        )).toList(),
                      ),
                    ),

                  const SizedBox(height: 30),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        // إحصائيات وبطاقة التواصل
                        StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('maintenance_requests')
                              .where('assigned_engineer_id', isEqualTo: uid)
                              .where('status', isEqualTo: 'completed')
                              .snapshots(),
                          builder: (ctx, snap) {
                            final completed = snap.hasData ? snap.data!.docs.length : 0;
                            return Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 8))],
                                border: Border.all(color: Colors.grey.withOpacity(0.1)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  _buildStatItem(double.parse(rating) > 0 ? rating : '--', "التقييم", Icons.star_rounded, const Color(0xFFF59E0B)),
                                  Container(width: 1, height: 40, color: Colors.grey[200]),
                                  _buildStatItem("$completed", "المنجزة", Icons.check_circle_rounded, const Color(0xFF10B981)),
                                  Container(width: 1, height: 40, color: Colors.grey[200]),
                                  _buildStatItem(phone, "الهاتف", Icons.phone_rounded, const Color(0xFF5D8BF4)),
                                ],
                              ),
                            );
                          },
                        ),
                        
                        const SizedBox(height: 15),

                        // البريد الإلكتروني
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 20, offset: const Offset(0, 8))],
                            border: Border.all(color: Colors.grey.withOpacity(0.1)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF8B5CF6).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.email_rounded, color: Color(0xFF8B5CF6), size: 20),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text("البريد الإلكتروني", style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w600)),
                                    const SizedBox(height: 2),
                                    Text(email, style: const TextStyle(color: Colors.black87, fontSize: 14, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 30),
                        
                        // إدارة الحساب
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(right: 10, bottom: 12),
                              child: Text("إدارة الحساب", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                            ),
                            _buildProfileOption(context, "الوثائق المرفوعة (الهوية)", Icons.document_scanner_rounded, () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdateIdentityScreen()));
                            }),
                            _buildProfileOption(context, "تحديث الخدمات والمهارات", Icons.miscellaneous_services_rounded, () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdateServicesScreen()));
                            }),
                            _buildProfileOption(context, "سجل الصيانات والإصلاحات", Icons.history_rounded, () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const EngineerHistoryScreen()));
                            }),
                            
                            const SizedBox(height: 20),
                            
                            _buildProfileOption(context, "تسجيل الخروج", Icons.logout_rounded, () => _logout(context), isLogout: true),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatItem(String value, String label, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 26),
        const SizedBox(height: 6),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 10)),
      ],
    );
  }



  Widget _buildProfileOption(BuildContext context, String title, IconData icon, VoidCallback onTap, {bool isLogout = false}) {
    final baseColor = isLogout ? Colors.redAccent : const Color(0xFF1E3A8A);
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
                    color: isLogout ? Colors.red[50] : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: baseColor, size: 22),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isLogout ? Colors.red[700] : Colors.black87,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Colors.grey[400]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}