import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'tabs/home_tab.dart';
import 'tabs/requests_tab.dart';
import 'tabs/tasks_tab.dart';
import 'tabs/profile_tab.dart';
import 'notifications_screen.dart'; 
import 'package:google_fonts/google_fonts.dart';

class EngineerMainScreen extends StatefulWidget {
  const EngineerMainScreen({super.key});

  @override
  State<EngineerMainScreen> createState() => _EngineerMainScreenState();
}

class _EngineerMainScreenState extends State<EngineerMainScreen> {
  int _currentIndex = 0; // نبدأ من الرئيسية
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

  final List<String> _titles = [
    'الرئيسية',
    'مهامي الحالية',
    'طلبات الصيانة المتاحة',
    'حسابي',
  ];

  final List<Widget> _pages = [
    const HomeTab(),
    const TasksTab(),
    const RequestsTab(),
    const ProfileTab(),
  ];

  Widget _getAppBarTitle() {
    if (_currentIndex == 0) {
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
    
    return Text(
      _titles[_currentIndex],
      style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 20),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // للسماح للمحتوى بالامتداد خلف شريط التنقل العائم
      extendBodyBehindAppBar: _currentIndex == 0, // لدمج الهيدر مع الـ AppBar في الرئيسية
      appBar: AppBar(
        title: _getAppBarTitle(),
        backgroundColor: Colors.transparent, // شفافية ليدمج مع الخلفية الثلجية
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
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
                  color: _currentIndex == 0 ? Colors.white.withOpacity(0.15) : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: _currentIndex == 0 ? [] : [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                ),
                child: IconButton(
                  icon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text(unreadCount.toString()),
                    child: Icon(Icons.notifications_active_outlined, color: _currentIndex == 0 ? Colors.white : const Color(0xFF0F172A)),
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
              if (_currentIndex < _activatedTabs.length) {
                _activatedTabs[_currentIndex] = true;
              }
              return IndexedStack(
                index: _currentIndex,
                children: List.generate(_pages.length, (index) {
                  if (index < _activatedTabs.length && !_activatedTabs[index]) {
                    return const SizedBox.shrink();
                  }
                  return _pages[index];
                }),
              );
            }
          ),
          
          // بطاقة التحذير تطفو فوق المحتوى
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid).snapshots(),
            builder: (context, snapshot) {
              final data = snapshot.data?.data() as Map<String, dynamic>?;
              final status = data?['status'] ?? '';
              
              Widget? warningCard;
              final specialization = data?['specialization'];
              final deviceCategories = data?['device_categories'] as List<dynamic>?;
              
              final bool hasSpecializationString = specialization != null && specialization.toString().trim().isNotEmpty && specialization != 'غير محدد';
              final bool hasDeviceCategories = deviceCategories != null && deviceCategories.isNotEmpty;
              final bool hasSpecialization = hasSpecializationString || hasDeviceCategories;
              
              if (status == 'rejected') {
                warningCard = _buildPremiumWarningCard(
                  "تم رفض بعض الوثائق: ${data?['rejection_reason'] ?? 'يرجى إعادة رفعها'}",
                  Colors.red,
                  Icons.error_outline,
                );
              } else if (!hasSpecialization || status == 'incomplete') {
                warningCard = _buildPremiumWarningCard(
                  "مرحباً بك! يرجى إكمال وثائق الهوية واختيار تخصصك الفني من قسم (حسابي) لتتمكن من استقبال الطلبات.",
                  Colors.orange,
                  Icons.engineering,
                );
              } else if (status == 'pending' && hasSpecialization) {
                warningCard = _buildPremiumWarningCard(
                  "حسابك قيد المراجعة. سيتم تفعيل حسابك قريباً.",
                  const Color(0xFF3B82F6),
                  Icons.info_outline_rounded,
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
            }
          ),
        ],
      ),
      bottomNavigationBar: _buildFloatingGlassNavBar(),
    );
  }

  // بناء بطاقة التنبيه الفاخرة
  Widget _buildPremiumWarningCard(String text, Color primaryColor, IconData icon) {
    return Container(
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
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.right,
              style: TextStyle(color: primaryColor.withOpacity(0.9), fontWeight: FontWeight.bold, fontSize: 12, height: 1.4),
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
              _buildNavItem(0, Icons.home_filled, 'الرئيسية'),
              _buildNavItem(1, Icons.handyman_outlined, 'مهامي'),
              _buildNavItem(2, Icons.search, 'الطلبات'),
              _buildNavItem(3, Icons.person_outline, 'حسابي'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentIndex == index;
    final primaryColor = const Color(0xFF2563EB); // أزرق ملكي

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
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