import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../admin_employees_screen.dart';
import '../../../services/sms_service.dart';

class AdminDashboardTab extends StatefulWidget {
  final String userRole;
  const AdminDashboardTab({super.key, this.userRole = 'admin'});

  @override
  State<AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<AdminDashboardTab> {
  late Future<Map<String, int>> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = _fetchStats();
  }

  Future<Map<String, int>> _fetchStats() async {
    final results = await Future.wait([
      FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'hospital').where('status', isEqualTo: 'active').count().get(),
      FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'engineer').where('status', isEqualTo: 'active').count().get(),
      FirebaseFirestore.instance.collection('users').where('status', isEqualTo: 'pending').count().get(),
      FirebaseFirestore.instance.collection('maintenance_requests').where('status', isEqualTo: 'open').count().get(),
      FirebaseFirestore.instance.collection('maintenance_requests').where('status', isEqualTo: 'in_progress').count().get(),
      FirebaseFirestore.instance.collection('maintenance_requests').where('status', isEqualTo: 'completed').count().get(),
      FirebaseFirestore.instance.collection('devices').count().get(),
    ]);
    return {
      'hospitals': results[0].count ?? 0,
      'engineers': results[1].count ?? 0,
      'pending': results[2].count ?? 0,
      'open_requests': results[3].count ?? 0,
      'in_progress': results[4].count ?? 0,
      'completed': results[5].count ?? 0,
      'devices': results[6].count ?? 0,
    };
  }

  double _calculateCompletionRate(int total, int completed) {
    if (total == 0) return 0.0;
    return completed / total;
  }

  @override
  Widget build(BuildContext context) {
    final paddingTop = MediaQuery.of(context).padding.top;
    final headerHeight = paddingTop + (widget.userRole == 'admin' ? 140.0 : 100.0);

    return FutureBuilder<Map<String, int>>(
      future: _statsFuture,
      builder: (context, snapshot) {
        return Stack(
          children: [
            // ================= BODY القابل للتمرير (يُطبع أولاً ليكون تحت الهيدر) =================
            Positioned.fill(
              child: RefreshIndicator(
                onRefresh: () async {
                  setState(() {
                    _statsFuture = _fetchStats();
                  });
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, headerHeight + 50, 20, 20),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("نظرة عامة على النظام", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                        const SizedBox(height: 5),
                        Text("اسحب للأسفل لتحديث الإحصائيات", style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                        const SizedBox(height: 20),

                        if (!snapshot.hasData)
                          const Center(child: CircularProgressIndicator())
                        else ...[
                          GridView.count(
                            crossAxisCount: 2,
                            crossAxisSpacing: 15,
                            mainAxisSpacing: 15,
                            childAspectRatio: 0.95,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              _buildPremiumStatCard("مستشفيات نشطة", "${snapshot.data!['hospitals']}", Icons.local_hospital_rounded, [const Color(0xFFEF4444), const Color(0xFFF87171)]),
                              _buildPremiumStatCard("مهندسون نشطون", "${snapshot.data!['engineers']}", Icons.engineering, [const Color(0xFF3B82F6), const Color(0xFF60A5FA)]),
                              _buildPremiumStatCard("حسابات معلقة", "${snapshot.data!['pending']}", Icons.pending_actions_rounded, [const Color(0xFFF59E0B), const Color(0xFFFBBF24)]),
                              _buildPremiumStatCard("أجهزة مسجلة", "${snapshot.data!['devices']}", Icons.biotech_rounded, [const Color(0xFF8B5CF6), const Color(0xFFA78BFA)]),
                            ],
                          ),
                          const SizedBox(height: 25),
                          
                          // إحصائيات الصيانة (مستطيلة ومتقاربة)
                          const Text("إحصائيات الصيانة", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                          const SizedBox(height: 8), // مسافة متقاربة
                          
                          _buildPremiumRectangularCard(
                            "طلبات مفتوحة", 
                            "${snapshot.data!['open_requests']}", 
                            Icons.inbox_rounded, 
                            [const Color(0xFF2563EB), const Color(0xFF06B6D4)]
                          ),
                          _buildPremiumRectangularCard(
                            "صيانة جارية", 
                            "${snapshot.data!['in_progress']}", 
                            Icons.build_circle_rounded, 
                            [const Color(0xFFF97316), const Color(0xFFFBBF24)]
                          ),
                          _buildPremiumRectangularCard(
                            "صيانة مكتملة", 
                            "${snapshot.data!['completed']}", 
                            Icons.check_circle_rounded, 
                            [const Color(0xFF10B981), const Color(0xFF34D399)]
                          ),

                          const SizedBox(height: 25),
                          
                          // Rate Card
                          Builder(
                            builder: (ctx) {
                              final totalReqs = snapshot.data!['open_requests']! + snapshot.data!['in_progress']! + snapshot.data!['completed']!;
                              final compRate = _calculateCompletionRate(totalReqs, snapshot.data!['completed']!);
                              return _buildCompletionRateCard(compRate, snapshot.data!['completed']!, totalReqs);
                            }
                          ),
                          const SizedBox(height: 25),
                          
                          // زر تجربة الرسائل النصية
                          if (widget.userRole == 'admin')
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('جاري إرسال رسالة اختبار...')),
                                  );
                                  // استبدل الرقم برقم هاتفك الموثق في Twilio للاختبار
                                  bool success = await SmsService.sendSms(
                                    targetPhone: '+967781623751',
                                    message: 'رسالة اختبار من TechReex 🚀! الخدمة تعمل بنجاح.',
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(success ? '✅ تم إرسال الرسالة بنجاح' : '❌ فشل إرسال الرسالة'),
                                        backgroundColor: success ? Colors.green : Colors.red,
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.sms_rounded, color: Colors.white),
                                label: const Text("تجربة إرسال SMS لرقمي (781623751)", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981),
                                  padding: const EdgeInsets.symmetric(vertical: 15),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                ),
                              ),
                            ),

                          const SizedBox(height: 100), // مساحة إضافية أسفل الشاشة لشريط التنقل
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ================= HEADER الثابت (يُطبع ثانياً ليكون فوق الجريد) =================
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.only(
                      top: paddingTop + 40,
                      left: 20,
                      right: 20,
                      bottom: widget.userRole == 'admin' ? 60 : 40,
                    ),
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
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _WavyLinesPainter(paddingTop),
                          ),
                        ),
                        Directionality(
                          textDirection: TextDirection.rtl,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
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
                                      widget.userRole == 'admin' ? "المدير العام" : "موظف الإدارة",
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
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
                                ),
                                child: const Icon(Icons.admin_panel_settings, color: Colors.white, size: 28),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.userRole == 'admin')
                    Positioned(
                      bottom: -25,
                      left: 20,
                      right: 20,
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Container(
                          decoration: BoxDecoration(
                            boxShadow: [BoxShadow(color: const Color(0xFF1E3A8A).withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 10))],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminEmployeesScreen()));
                            },
                            icon: const Icon(Icons.manage_accounts, color: Colors.white),
                            label: const Text("إدارة الموظفين والصلاحيات", style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E3A8A),
                              minimumSize: const Size(double.infinity, 55),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPremiumRectangularCard(String title, String value, IconData icon, List<Color> gradientColors) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: gradientColors[0].withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              left: -20,
              bottom: -20,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 15),
                      Text(
                        title,
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Text(
                    value,
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletionRateCard(double rate, int completed, int total) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.analytics_rounded, color: Color(0xFF10B981), size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    "معدل إنجاز المنصة",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Text(
                "${(rate * 100).toStringAsFixed(1)}%",
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF10B981),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: rate,
              minHeight: 10,
              backgroundColor: Colors.grey[200],
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
            ),
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "الطلبات المكتملة: $completed",
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
              Text(
                "إجمالي الطلبات: $total",
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ],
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
