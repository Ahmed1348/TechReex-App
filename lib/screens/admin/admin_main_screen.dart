import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../auth/login_screen.dart';
import 'tabs/admin_dashboard_tab.dart';
import 'tabs/admin_pending_tab.dart';
import 'tabs/admin_users_tab.dart';
import 'tabs/admin_requests_tab.dart';
import 'tabs/admin_devices_tab.dart';
import 'tabs/admin_support_tab.dart';
import 'admin_notifications_screen.dart';
import 'package:google_fonts/google_fonts.dart';

class AdminMainScreen extends StatefulWidget {
  const AdminMainScreen({super.key});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  int _currentIndex = 0;
  bool _isLoading = true;
  
  String _userRole = 'admin';
  Map<String, dynamic> _permissions = {};

  List<Widget> _tabs = [];
  List<String> _titles = [];
  List<BottomNavigationBarItem> _navItems = [];
  
  // تتبع التبويبات التي تمت زيارتها لتحميلها بذكاء (Lazy Loading)
  final List<bool> _activatedTabs = List.generate(6, (index) => false);

  @override
  void initState() {
    super.initState();
    _loadUserData();
    
    // التحميل المسبق الذكي (Background Pre-fetching):
    // ننتظر ثانية ونصف حتى تنتهي حركة الدخول السلسة وتظهر لوحة التحكم
    // ثم نقوم بتفعيل وبناء باقي التبويبات بصمت في الخلفية
    // هكذا عندما ينقر المستخدم على أي تبويبة، سيجد بياناتها جاهزة فوراً وبدون أي انتظار!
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

  Future<void> _loadUserData() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (doc.exists && mounted) {
        setState(() {
          _userRole = doc.data()!['role'] ?? 'admin';
          _permissions = doc.data()!['permissions'] ?? {};
          _buildTabs();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _buildTabs() {
    _tabs = [];
    _titles = [];
    _navItems = [];

    // Dashboard is always available
    _tabs.add(AdminDashboardTab(userRole: _userRole));
    _titles.add("لوحة التحكم");
    _navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: "الرئيسية"));

    final bool isSuperAdmin = _userRole == 'admin';

    if (isSuperAdmin || _permissions['verify_engineers'] == true || _permissions['verify_hospitals'] == true) {
      _tabs.add(const AdminPendingTab());
      _titles.add("طلبات التسجيل");
      _navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.pending_actions_rounded), label: "التوثيق"));
      
      _tabs.add(AdminUsersTab(userRole: _userRole));
      _titles.add("المستخدمون");
      _navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.people_rounded), label: "المستخدمون"));
    }

    // Operations Dept
    if (isSuperAdmin || _permissions['monitor_live_requests'] == true || _permissions['manage_active_tasks'] == true) {
      _tabs.add(const AdminRequestsTab());
      _titles.add("طلبات الصيانة");
      _navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.build_circle_rounded), label: "العمليات"));
    }

    // Devices 
    if (isSuperAdmin || _permissions['verify_hospitals'] == true) {
      _tabs.add(const AdminDevicesTab());
      _titles.add("الأجهزة المسجلة");
      _navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.biotech_rounded), label: "الأجهزة"));
    }

    // QA & Support Dept
    if (isSuperAdmin || _permissions['chat_support'] == true || _permissions['manage_disputes'] == true || _permissions['view_ratings'] == true) {
      _tabs.add(const AdminSupportTab());
      _titles.add("الشكاوى والدعم");
      _navItems.add(const BottomNavigationBarItem(icon: Icon(Icons.mark_email_unread_rounded), label: "الدعم"));
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("تسجيل الخروج", textAlign: TextAlign.right),
        content: const Text("هل تريد تسجيل الخروج من لوحة التحكم؟", textAlign: TextAlign.right),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("خروج"),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (r) => false);
      }
    }
  }

  Widget _getAppBarTitle() {
    if (_currentIndex == 0) {
      return Text(
        "TechReex",
        style: GoogleFonts.montserratAlternates(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          color: Colors.white,
          shadows: [
            Shadow(color: Colors.black.withOpacity(0.2), blurRadius: 5, offset: const Offset(0, 3)),
          ]
        ),
      );
    }
    if (_currentIndex < _titles.length) {
      return Text(
        _titles[_currentIndex], 
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)
      );
    }
    return const SizedBox();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF1F5F9),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A))),
      );
    }

    return Scaffold(
      extendBody: true, // للسماح للمحتوى بالامتداد خلف شريط التنقل العائم
      extendBodyBehindAppBar: _currentIndex == 0, // لدمج الهيدر مع الـ AppBar في الرئيسية
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: _getAppBarTitle(),
        centerTitle: true,
        backgroundColor: _currentIndex == 0 ? Colors.transparent : const Color(0xFF1E3A8A), // شفافية ليدمج مع الخلفية الثلجية
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          if (_userRole == 'admin' || _permissions['verify_engineers'] == true || _permissions['verify_hospitals'] == true)
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').where('status', isEqualTo: 'pending').snapshots(),
              builder: (context, snapshot) {
                final count = snapshot.data?.docs.length ?? 0;
                return Container(
                  margin: const EdgeInsets.only(left: 15),
                  decoration: BoxDecoration(
                    color: _currentIndex == 0 ? Colors.white.withOpacity(0.15) : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.notifications_active_outlined, color: Colors.white),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminNotificationsScreen(
                                userRole: _userRole,
                                permissions: _permissions,
                              ),
                            ),
                          );
                        },
                      ),
                      if (count > 0)
                        Positioned(
                          top: 8, right: 8,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                            child: Text("$count", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          IconButton(icon: const Icon(Icons.logout_rounded, color: Colors.white), onPressed: _logout),
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Builder(
          builder: (context) {
            // تفعيل التبويبة الحالية
            if (_currentIndex < _activatedTabs.length) {
              _activatedTabs[_currentIndex] = true;
            }
            return IndexedStack(
              index: _currentIndex,
              children: List.generate(_tabs.length, (index) {
                // إذا لم يتم زيارة التبويبة من قبل، لا تقم ببنائها لتوفير الإنترنت والذاكرة
                if (index < _activatedTabs.length && !_activatedTabs[index]) {
                  return const SizedBox.shrink();
                }
                return _tabs[index];
              }),
            );
          }
        ),
      ),
      bottomNavigationBar: _buildFloatingGlassNavBar(),
    );
  }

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
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(_navItems.length, (index) {
                return _buildNavItem(index, _navItems[index].icon as Icon, _navItems[index].label!);
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, Icon iconWidget, String label) {
    final isSelected = _currentIndex == index;
    final primaryColor = const Color(0xFF1E3A8A); // Admin Blue

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutQuint,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                iconWidget.icon,
                color: isSelected ? primaryColor : Colors.grey[500],
                size: 24, // Slightly smaller to fit 6 icons
              ),
            ),
            if (isSelected) ...[
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 10, // Smaller font for fitting
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
