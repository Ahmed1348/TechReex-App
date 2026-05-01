import 'dart:ui';
import 'package:flutter/material.dart';
// استيراد التابات (تأكد من مطابقة المسارات لديك)
import 'tabs/hospital_home_tab.dart';
import 'tabs/devices_tab.dart';
import 'tabs/maintenance_requests_tab.dart';
import 'tabs/hospital_profile_tab.dart';
import 'notifications_screen.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'profile/update_hospital_docs_screen.dart';

class HospitalMainScreen extends StatefulWidget {
  const HospitalMainScreen({super.key});

  @override
  State<HospitalMainScreen> createState() => _HospitalMainScreenState();
}

class _HospitalMainScreenState extends State<HospitalMainScreen> {
  int _selectedIndex = 0; // نبدأ من اليمين (الرئيسية)
  final List<bool> _activatedTabs = List.generate(4, (index) => false);

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() {
          for (int i = 0; i < _activatedTabs.length; i++) {
            _activatedTabs[i] = true;
          }
        });
      }
    });
  }

  // قائمة الصفحات الأساسية
  final List<Widget> _pages = [
    const HospitalHomeTab(),        // 0
    const DevicesTab(),             // 1
    const MaintenanceRequestsTab(), // 2
    const HospitalProfileTab(),     // 3
  ];

  Widget _getAppBarTitle() {
    if (_selectedIndex == 0) {
      // الشعار الأبيض الملكي للصفحة الرئيسية
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "TechReex",
            style: GoogleFonts.montserratAlternates(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              color: Colors.white,
            ),
          ),
        ],
      );
    }
    
    // باقي الصفحات المحافظة على التسمية المعتادة
    String titleText;
    switch (_selectedIndex) {
      case 1: titleText = "الأجهزة الطبية"; break;
      case 2: titleText = "طلبات الصيانة"; break;
      case 3: titleText = "حسابي"; break;
      default: titleText = "TechReex"; break;
    }
    return Text(titleText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Color(0xFF0F172A)));
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // للسماح للمحتوى بالامتداد خلف شريط التنقل العائم
      extendBodyBehindAppBar: _selectedIndex == 0, // لدمج الهيدر مع الـ AppBar في الرئيسية
      appBar: AppBar(
        title: _getAppBarTitle(),
        centerTitle: true,
        backgroundColor: Colors.transparent, // شفافية ليدمج مع الخلفية الثلجية
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false, 
        actions: [
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('notifications')
                .where('targetUserId', isEqualTo: FirebaseAuth.instance.currentUser?.uid)
                .where('isRead', isEqualTo: false)
                .snapshots(),
            builder: (context, snapshot) {
              int unreadCount = snapshot.hasData ? snapshot.data!.docs.length : 0;
              return Container(
                margin: const EdgeInsets.only(left: 15),
                decoration: BoxDecoration(
                  color: _selectedIndex == 0 ? Colors.white.withOpacity(0.15) : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: _selectedIndex == 0 ? [] : [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                ),
                child: IconButton(
                  icon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text(unreadCount.toString()),
                    child: Icon(Icons.notifications_active_outlined, color: _selectedIndex == 0 ? Colors.white : const Color(0xFF0F172A)),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // الصفحات الأساسية في الخلفية (مع التحميل الذكي المسبق)
          Builder(
            builder: (context) {
              if (_selectedIndex < _activatedTabs.length) {
                _activatedTabs[_selectedIndex] = true;
              }
              return IndexedStack(
                index: _selectedIndex,
                children: List.generate(_pages.length, (index) {
                  if (index < _activatedTabs.length && !_activatedTabs[index]) {
                    return const SizedBox.shrink();
                  }
                  return _pages[index];
                }),
              );
            }
          ),
          
          // رسالة التحذير تطفو فوق المحتوى بشكل مرتب
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData || !snapshot.data!.exists) return const SizedBox.shrink();
              final data = snapshot.data!.data() as Map<String, dynamic>;
              final status = data['status'] ?? 'pending';
              
              Widget? warningCard;
              if (status == 'incomplete') {
                warningCard = _buildPremiumWarningCard(
                  text: "يرجى استكمال بيانات المنشأة الطبية لتفعيل الحساب وإضافة الأجهزة.",
                  primaryColor: Colors.orange,
                  icon: Icons.warning_amber_rounded,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdateHospitalDocsScreen())),
                );
              } else if (status == 'pending') {
                warningCard = _buildPremiumWarningCard(
                  text: "طلبك قيد المراجعة. سيتم تفعيل حسابك قريباً.",
                  primaryColor: const Color(0xFF3B82F6),
                  icon: Icons.hourglass_empty_rounded,
                );
              }

              if (warningCard != null) {
                return SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: kToolbarHeight),
                      child: warningCard,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      bottomNavigationBar: _buildFloatingGlassNavBar(),
    );
  }

  // بناء بطاقة التنبيه الفاخرة
  Widget _buildPremiumWarningCard({required String text, required Color primaryColor, required IconData icon, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: primaryColor.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5))
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (onTap != null) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.arrow_back_ios, size: 14, color: Colors.black54)),
            Expanded(
              child: Text(
                text,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: primaryColor.withOpacity(0.9), 
                  fontWeight: FontWeight.bold, 
                  fontSize: 12,
                  // تم إزالة height لمنع قص الخط العربي في أجهزة سامسونج
                ),
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: primaryColor, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  // بناء شريط التنقل العائم الزجاجي
  Widget _buildFloatingGlassNavBar() {
    return Container(
      margin: const EdgeInsets.only(bottom: 0, left: 20, right: 20),
      height: 75,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: Colors.white.withOpacity(0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 30,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNavItem(0, Icons.home_outlined, 'الرئيسية'),
              _buildNavItem(1, Icons.biotech_outlined, 'الأجهزة'),
              _buildNavItem(2, Icons.build_circle_outlined, 'الطلبات'),
              _buildNavItem(3, Icons.person_outline, 'حسابي'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _selectedIndex == index;
    final primaryColor = const Color(0xFF2563EB);

    return GestureDetector(
      onTap: () => _onItemTapped(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutQuint,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.15 : 1.0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(
                icon,
                color: isSelected ? primaryColor : Colors.grey[500],
                size: 26,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}