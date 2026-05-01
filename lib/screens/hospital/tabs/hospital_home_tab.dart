import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../global_search_screen.dart';

class HospitalHomeTab extends StatelessWidget {
  const HospitalHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
        builder: (context, userSnap) {
          final hospitalName = userSnap.hasData && userSnap.data!.exists
              ? (userSnap.data!.data() as Map<String, dynamic>)['hospital_name'] ?? 'مستشفى'
              : 'مستشفى';

          return Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  // الخلفية العلوية ذات التدرج اللوني الفاخر
                  // الخلفية العلوية ذات التدرج اللوني الفاخر
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(35),
                        bottomRight: Radius.circular(35),
                      ),
                    ),
                    child: Stack(
                      children: [
                        // الخطوط المموجة الفنية بـ 4 ألوان
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _WavyLinesPainter(MediaQuery.of(context).padding.top),
                          ),
                        ),
                        // المحتوى الأصلي للهيدر
                        Padding(
                          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 60, left: 20, right: 20, bottom: 60),
                          child: Directionality(
                            textDirection: TextDirection.rtl,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // النص على اليمين
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "مرحباً بك مجدداً 👋",
                                        style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        hospitalName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.5,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                // مساحة الإعلانات المصغرة (Ad Banner) بدلاً من أيقونة المستشفى
                                const _MiniAdBanner(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // شريط البحث العائم
                  Positioned(
                    bottom: -25,
                    left: 20,
                    right: 20,
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const GlobalSearchScreen()));
                        },
                        child: Container(
                          height: 55,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(color: const Color(0xFF1E3A8A).withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10)),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded, color: Color(0xFF3B82F6), size: 24),
                              const SizedBox(width: 12),
                              Text(
                                "ابحث عن جهاز أو طلب صيانة...",
                                style: TextStyle(color: Colors.grey[400], fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 45),

              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('maintenance_requests')
                      .where('hospital_id', isEqualTo: uid)
                      .snapshots(),
                  builder: (context, snap) {
                    int open = 0, inProgress = 0, completed = 0;
                    if (snap.hasData) {
                      for (var doc in snap.data!.docs) {
                        final s = (doc.data() as Map<String, dynamic>)['status'];
                        if (s == 'open') open++;
                        else if (s == 'in_progress') inProgress++;
                        else if (s == 'completed') completed++;
                      }
                    }

                    return Padding(
                      padding: const EdgeInsets.all(20),
                      child: GridView.count(
                        crossAxisCount: 2,
                        crossAxisSpacing: 15,
                        mainAxisSpacing: 15,
                        childAspectRatio: 0.95, // نسبة مضمونة تمنع BOTTOM OVERFLOW على جميع الأجهزة
                        children: [
                          _buildPremiumStatCard(
                            "طلبات مفتوحة", 
                            "$open", 
                            Icons.pending_actions_rounded, 
                            [const Color(0xFF2563EB), const Color(0xFF06B6D4)],
                          ),
                          _buildPremiumStatCard(
                            "قيد الإصلاح", 
                            "$inProgress", 
                            Icons.build_circle_rounded, 
                            [const Color(0xFFF97316), const Color(0xFFFBBF24)],
                          ),
                          _buildPremiumStatCard(
                            "صيانة مكتملة", 
                            "$completed", 
                            Icons.check_circle_rounded, 
                            [const Color(0xFF10B981), const Color(0xFF34D399)],
                          ),
                          _buildPremiumStatCard(
                            "إجمالي الطلبات", 
                            "${open + inProgress + completed}", 
                            Icons.dashboard_customize_rounded, 
                            [const Color(0xFF6366F1), const Color(0xFF8B5CF6)],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPremiumStatCard(String title, String value, IconData icon, List<Color> gradientColors) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // شكل هندسي هادئ في الخلفية لمنع التداخل البصري مع الأيقونات
            Positioned(
              left: -30,
              bottom: -30,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.07),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            // المحتوى الرئيسي
            Padding(
              padding: const EdgeInsets.all(16),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(14),
                            // تم إزالة الإطار لمنع مشاكل العرض (الخطوط المزعجة) في بعض أجهزة الأندرويد
                          ),
                          child: Icon(icon, color: Colors.white, size: 28),
                        ),
                        const Icon(Icons.arrow_outward_rounded, color: Colors.white54, size: 20),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            value,
                            style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            title,
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WavyLinesPainter extends CustomPainter {
  final double paddingTop;
  _WavyLinesPainter(this.paddingTop);

  @override
  void paint(Canvas canvas, Size size) {
    // الألوان الأربعة للبطاقات (نفس ألوان البطاقات بالأسفل)
    final colors = [
      Colors.orange, // قيد الإصلاح
      Colors.blue,   // طلبات مفتوحة
      const Color(0xFF8B5CF6), // إجمالي الطلبات (بنفسجي)
      const Color(0xFF10B981), // مكتملة (أخضر)
    ];

    // نقطة البداية: بالقرب من منتصف الشاشة (بجانب الشعار)
    double startX = size.width / 2 + 10; 
    double startY = paddingTop + 15;

    // نقطة النهاية: ممتدة نحو اليسار لتملأ المساحة بشكل فني
    double endX = -40.0;
    double endY = paddingTop + 10.0;

    for (int i = 0; i < 4; i++) {
      final paint = Paint()
        ..color = colors[i].withOpacity(0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5; // خطوط أعرض قليلاً

      final path = Path();
      path.moveTo(startX, startY);
      
      // معادلة رياضية لجعل كل خط يتموج بشكل مختلف ويرتفع للأعلى (بعيداً عن الإعلانات)
      double offset1 = (i * 20.0);
      double offset2 = (i * -15.0); // القيمة السالبة ترفع الخط للأعلى

      path.cubicTo(
        size.width * 0.4 + offset1, startY + offset2,
        size.width * 0.2 - offset1, endY + offset2,
        endX, endY + (i * 12) // تباعد النهايات بشكل أقل
      );

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniAdBanner extends StatefulWidget {
  const _MiniAdBanner({Key? key}) : super(key: key);

  @override
  State<_MiniAdBanner> createState() => _MiniAdBannerState();
}

class _MiniAdBannerState extends State<_MiniAdBanner> {
  final PageController _controller = PageController();
  int _currentPage = 0;
  Timer? _timer;

  final List<Map<String, dynamic>> _ads = [
    {"text": "خصم 20% للصيانة", "icon": Icons.discount_rounded, "color": Colors.amber},
    {"text": "أفضل المهندسين", "icon": Icons.star_rounded, "color": Colors.orange},
    {"text": "صيانة فورية الآن", "icon": Icons.flash_on_rounded, "color": Colors.yellow},
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (Timer timer) {
      if (_currentPage < _ads.length - 1) {
        _currentPage++;
      } else {
        _currentPage = 0;
      }
      if (_controller.hasClients) {
        _controller.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutBack,
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 155,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: PageView.builder(
          controller: _controller,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _ads.length,
          itemBuilder: (context, index) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(_ads[index]["icon"], color: _ads[index]["color"], size: 18),
                const SizedBox(width: 6),
                Text(
                  _ads[index]["text"],
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}