import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, userSnap) {
          if (userSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final userData = userSnap.data?.data() as Map<String, dynamic>?;
          final name = userData?['full_name'] ?? 'المهندس';
          final rating = (userData?['rating'] ?? 0.0).toDouble();

          return Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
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
                          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 60, left: 20, right: 20, bottom: 40),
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
                                        "م. $name",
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
                                // مساحة الإعلانات المصغرة (Ad Banner)
                                const _MiniAdBanner(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('maintenance_requests')
                      .where('assigned_engineer_id', isEqualTo: uid)
                      .snapshots(),
                  builder: (context, snap) {
                    int active = 0, completed = 0;
                    if (snap.hasData) {
                      for (var doc in snap.data!.docs) {
                        final s = (doc.data() as Map<String, dynamic>)['status'];
                        if (s == 'in_progress' || s == 'awaiting_parts') active++;
                        if (s == 'completed') completed++;
                      }
                    }

                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            crossAxisSpacing: 15,
                            mainAxisSpacing: 15,
                            childAspectRatio: 0.95, // نسبة العرض للطول أصبحت مستطيلة وأكثر أناقة
                            children: [
                              _buildPremiumStatCard(
                                "قيد الإصلاح", 
                                "$active", 
                                Icons.build_circle_rounded, 
                                [const Color(0xFFF97316), const Color(0xFFFBBF24)],
                              ),
                              _buildPremiumStatCard(
                                "مهام منجزة", 
                                "$completed", 
                                Icons.check_circle_rounded, 
                                [const Color(0xFF10B981), const Color(0xFF34D399)],
                              ),
                              _buildPremiumStatCard(
                                "إجمالي المهام", 
                                "${active + completed}", 
                                Icons.dashboard_customize_rounded, 
                                [const Color(0xFF6366F1), const Color(0xFF8B5CF6)],
                              ),
                              _buildPremiumStatCard(
                                "التقييم العام", 
                                rating > 0 ? rating.toStringAsFixed(1) : "--", 
                                Icons.star_rounded, 
                                [const Color(0xFF2563EB), const Color(0xFF06B6D4)],
                              ),
                            ],
                          ),
                          
                          const SizedBox(height:0),
                          
                          // آخر الطلبات المسندة
                          Directionality(
                            textDirection: TextDirection.rtl,
                            child: Row(
                              children: [
                                const Icon(Icons.history_rounded, color: Color(0xFF1E3A8A), size: 22),
                                const SizedBox(width: 8),
                                const Text("آخر المهام", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 15),
                          
                          Directionality(
                            textDirection: TextDirection.rtl,
                            child: Builder(
                              builder: (context) {
                                if (!snap.hasData || snap.data!.docs.isEmpty) {
                                  return Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(30.0),
                                      child: Column(
                                        children: [
                                          Icon(Icons.assignment_turned_in_outlined, size: 50, color: Colors.grey[300]),
                                          const SizedBox(height: 10),
                                          Text("لا توجد مهام بعد", style: TextStyle(color: Colors.grey[500], fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  );
                                }
                                // Sort locally & take only last 2
                                final docs = snap.data!.docs.toList();
                                docs.sort((a, b) {
                                  final tA = (a.data() as Map)['accepted_at'] as Timestamp?;
                                  final tB = (b.data() as Map)['accepted_at'] as Timestamp?;
                                  if (tA == null && tB == null) return 0;
                                  if (tA == null) return 1;
                                  if (tB == null) return -1;
                                  return tB.compareTo(tA);
                                });
                                final latest = docs.take(2).toList();
                                return Column(
                                  children: latest.map((doc) {
                                    final d = doc.data() as Map<String, dynamic>;
                                    final status = d['status'] ?? '';
                                    final isCompleted = status == 'completed';
                                    
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 15),
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))
                                        ],
                                        border: Border.all(color: Colors.grey.withOpacity(0.1)),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: isCompleted ? Colors.green[50] : Colors.orange[50],
                                              borderRadius: BorderRadius.circular(16),
                                            ),
                                            child: Icon(
                                              isCompleted ? Icons.check_circle_rounded : Icons.build_circle_rounded,
                                              color: isCompleted ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                              size: 28,
                                            ),
                                          ),
                                          const SizedBox(width: 15),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(d['device_name'] ?? 'جهاز غير محدد', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                                                const SizedBox(height: 4),
                                                Text(d['hospital_name'] ?? 'مستشفى غير محدد', style: TextStyle(color: Colors.grey[600], fontSize: 13, fontWeight: FontWeight.w500)),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: isCompleted ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              isCompleted ? 'مكتمل' : 'نشط',
                                              style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                );
                              }
                            ),
                          ),
                          const SizedBox(height: 80),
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
    // الألوان الأربعة للبطاقات
    final colors = [
      Colors.orange, 
      Colors.blue,   
      const Color(0xFF8B5CF6), 
      const Color(0xFF10B981), 
    ];

    double startX = size.width / 2 + 10; 
    double startY = paddingTop + 15;
    double endX = -40.0;
    double endY = paddingTop + 10.0;

    for (int i = 0; i < 4; i++) {
      final paint = Paint()
        ..color = colors[i].withOpacity(0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;

      final path = Path();
      path.moveTo(startX, startY);
      
      double offset1 = (i * 20.0);
      double offset2 = (i * -15.0); 

      path.cubicTo(
        size.width * 0.4 + offset1, startY + offset2,
        size.width * 0.2 - offset1, endY + offset2,
        endX, endY + (i * 12) 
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
    {"text": "عضوية موثقة", "icon": Icons.verified_user_rounded, "color": Colors.greenAccent},
    {"text": "مكافآت التميز", "icon": Icons.star_rounded, "color": Colors.orange},
    {"text": "أرباحك ترتفع", "icon": Icons.trending_up_rounded, "color": Colors.yellow},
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
      width: 135,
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