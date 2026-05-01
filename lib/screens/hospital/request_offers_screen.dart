import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import '../chat/chat_screen.dart';
import '../../services/notification_service.dart';
import 'live_tracking_screen.dart';

class RequestOffersScreen extends StatefulWidget {
  final String requestId;
  final String deviceName;

  const RequestOffersScreen({super.key, required this.requestId, required this.deviceName});

  @override
  State<RequestOffersScreen> createState() => _RequestOffersScreenState();
}

class _RequestOffersScreenState extends State<RequestOffersScreen>
    with TickerProviderStateMixin {
  TabController? _tabController;
  String? _chatId;
  String? _assignedEngineerName;
  Map<String, dynamic> _reqData = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // الاستماع لتغييرات الطلب بشكل مستقل عن build()
    FirebaseFirestore.instance
        .collection('maintenance_requests')
        .doc(widget.requestId)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      final data = snap.exists ? snap.data() as Map<String, dynamic> : <String, dynamic>{};
      final newChatId = data['chat_id'] as String?;
      final hadChat = _chatId != null;
      final hasChat = newChatId != null;

      // إنشاء TabController فقط عند الحاجة (خارج build)
      if (hasChat && !hadChat) {
        _tabController?.dispose();
        _tabController = TabController(
          length: 2,
          vsync: this,
          initialIndex: 1, // ابدأ على تاب المحادثة
        );
      } else if (!hasChat && hadChat) {
        _tabController?.dispose();
        _tabController = null;
      }

      setState(() {
        _reqData = data;
        _chatId = newChatId;
        _assignedEngineerName = data['assigned_engineer_name'] as String?;
        _isLoading = false;
      });
    });
  }

  Future<void> _acceptOffer(BuildContext context, String offerId, Map<String, dynamic> offerData) async {
    final nav = Navigator.of(context, rootNavigator: true);
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (c) => const Center(child: CircularProgressIndicator()),
      );

      await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
        'status': 'in_progress',
        'assigned_engineer_id': offerData['engineer_id'],
        'assigned_engineer_name': offerData['engineer_name'],
        'accepted_offer_text': offerData['offer_text'] ?? '',
        'accepted_at': FieldValue.serverTimestamp(),
      });

      final reqSnap = await FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .get();
      final reqData = reqSnap.data()!;

      final chatRef = await FirebaseFirestore.instance.collection('chats').add({
        'request_id': widget.requestId,
        'hospital_id': reqData['hospital_id'],
        'hospital_name': reqData['hospital_name'],
        'engineer_id': offerData['engineer_id'],
        'engineer_name': offerData['engineer_name'],
        'device_name': widget.deviceName,
        'created_at': FieldValue.serverTimestamp(),
        'last_message': 'تم قبول العرض - ابدأ المراسلة والتفاوض',
        'last_message_at': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .update({'chat_id': chatRef.id});

      final hospitalName = reqData['hospital_name'] ?? 'المستشفى';

      // لا ننتظر الإشعار لكي لا يعلق التطبيق في حال بطء الشبكة
      NotificationService.sendNotification(
        targetUserId: offerData['engineer_id'],
        title: "مبروك! تم قبول عرضك 🎉",
        body: "قام $hospitalName بقبول عرضك لصيانة جهاز ${widget.deviceName}.",
        requestId: widget.requestId,
      ).catchError((e) => debugPrint("Notification Error: $e"));

      // إشعار للإدارة
      NotificationService.sendAdminNotification(
        title: "قبول عرض صيانة",
        body: "تم قبول عرض م. ${offerData['engineer_name']} من قبل $hospitalName لجهاز ${widget.deviceName}.",
        type: "offer_accepted",
        referenceId: widget.requestId,
      ).catchError((e) => debugPrint("Admin Notification Error: $e"));

      await chatRef.collection('messages').add({
        'text': '🎉 تم قبول عرض م. ${offerData['engineer_name']} لصيانة جهاز "${widget.deviceName}". يمكنكم الآن التواصل والتفاوض.',
        'sender_id': 'system',
        'sender_name': 'النظام',
        'sender_role': 'system',
        'created_at': FieldValue.serverTimestamp(),
      });

      nav.pop(); // أغلق مؤشر التحميل باستخدام الـ root navigator

      if (context.mounted) {
        // stream listener سيتولى تحديث الحالة تلقائياً والتبديل إلى واجهة المحادثة
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ تم قبول العرض! يمكنكم الآن التواصل والتفاوض",
                textAlign: TextAlign.right),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (nav.mounted) {
         nav.pop(); // أغلق مؤشر التحميل
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطأ: $e", textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// يجلب بيانات المهندس ويعرض نبذته الكاملة في Bottom Sheet
  Future<void> _showEngineerProfile(BuildContext context, String engineerId, String engineerName) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        builder: (_, scrollCtrl) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: FutureBuilder<DocumentSnapshot>(
            future: FirebaseFirestore.instance.collection('users').doc(engineerId).get(),
            builder: (ctx, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));
              }

              final data = snap.hasData && snap.data!.exists
                  ? snap.data!.data() as Map<String, dynamic>
                  : <String, dynamic>{};

              final imageBase64 = data['profile_image_base64'] as String?;
              final name = data['full_name'] ?? engineerName;
              final specialization = data['specialization'] ?? 'غير محدد';
              final phone = data['phone'] ?? 'غير متاح';
              final city = data['city'] ?? 'غير محدد';
              final rating = (data['rating'] ?? 0.0).toDouble();
              final additionalSkills = (data['additional_skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

              return ListView(
                controller: scrollCtrl,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 40, height: 4,
                      decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E3A8A), Color(0xFF1E1B4B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                          child: CircleAvatar(
                            radius: 38,
                            backgroundColor: const Color(0xFF5D8BF4),
                            backgroundImage: imageBase64 != null
                                ? MemoryImage(base64Decode(imageBase64))
                                : null,
                            child: imageBase64 == null
                                ? const Icon(Icons.person, size: 40, color: Colors.white)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text("م. $name", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(specialization, style: const TextStyle(color: Colors.white, fontSize: 12)),
                              ),
                              if (additionalSkills.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: additionalSkills.map((s) => Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.amber.withOpacity(0.9),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(s, style: const TextStyle(color: Colors.black87, fontSize: 10, fontWeight: FontWeight.bold)),
                                    )).toList(),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                                Text(rating > 0 ? "${rating.toStringAsFixed(1)} / 5.0" : "لا يوجد تقييم",
                                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
                                const SizedBox(width: 5),
                                const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                              ]),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("معلومات التواصل", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E3A8A))),
                          const SizedBox(height: 12),
                          _infoTile(Icons.phone_rounded, "رقم الجوال", phone),
                          _infoTile(Icons.location_city_rounded, "المدينة / المنطقة", city),
                          _infoTile(Icons.settings_suggest_rounded, "التخصص الفني", specialization),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("إحصائيات المهندس", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E3A8A))),
                          const SizedBox(height: 12),
                          FutureBuilder<QuerySnapshot>(
                            future: FirebaseFirestore.instance
                                .collection('maintenance_requests')
                                .where('assigned_engineer_id', isEqualTo: engineerId)
                                .where('status', isEqualTo: 'completed')
                                .get(),
                            builder: (ctx, tasksSnap) {
                              final completedCount = tasksSnap.hasData ? tasksSnap.data!.docs.length : 0;
                              return Row(
                                children: [
                                  Expanded(child: _statChip("$completedCount", "مهمة منجزة", Colors.green, Icons.check_circle_rounded)),
                                  const SizedBox(width: 10),
                                  Expanded(child: _statChip(rating > 0 ? rating.toStringAsFixed(1) : '--', "التقييم العام", Colors.orange, Icons.star_rounded)),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF5D8BF4), size: 20),
          const SizedBox(width: 8),
          Text("$label:", style: TextStyle(color: Colors.grey[500], fontSize: 12)),
          const SizedBox(width: 10),
          Expanded(child: Text(value, textAlign: TextAlign.left, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
        ],
      ),
    );
  }

  Widget _statChip(String value, String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 11), textAlign: TextAlign.center),
      ]),
    );
  }

  /// يعرض تفاصيل العرض الكامل مع تبويب المحادثة
  void _showOfferDetails(BuildContext context, String offerId, Map<String, dynamic> data, String engineerName, String? chatId) {
    final diagnosis = data['diagnosis'] as String?;
    final serviceDesc = data['service_description'] as String?;
    final cost = data['estimated_cost'];
    final currency = data['currency'] ?? 'SAR';
    final days = data['estimated_days'];
    final startDate = data['start_date'] as String?;
    final endDate = data['end_date'] as String?;
    final offerText = data['offer_text'] ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        // إذا يوجد محادثة، تظهر التبويبات
        if (chatId != null) {
          return _OfferWithChatSheet(
            chatId: chatId,
            engineerName: engineerName,
            deviceName: widget.deviceName,
            diagnosis: diagnosis,
            serviceDesc: serviceDesc,
            cost: cost,
            currency: currency,
            days: days,
            startDate: startDate,
            endDate: endDate,
            offerText: offerText,
            offerSectionBuilder: _offerSection,
          );
        }

        // لا يوجد محادثة بعد → عرض تفاصيل مع زر قبول
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (_, scrollCtrl) => Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFF1E3A8A).withOpacity(0.08), shape: BoxShape.circle),
                    child: const Icon(Icons.description_rounded, color: Color(0xFF1E3A8A), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('تفاصيل العرض الفني', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF1E3A8A))),
                      Text('م. $engineerName', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                    ],
                  )),
                ]),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (diagnosis != null && diagnosis.isNotEmpty) ...[
                        _offerSection(Icons.medical_services_outlined, 'التشخيص', diagnosis),
                        const SizedBox(height: 12),
                      ],
                      if (serviceDesc != null && serviceDesc.isNotEmpty) ...[
                        _offerSection(Icons.build_circle_outlined, 'وصف الخدمة', serviceDesc),
                        const SizedBox(height: 12),
                      ],
                      if (cost != null) ...[
                        _offerSection(Icons.attach_money_rounded, 'التكلفة التقديرية', '$cost $currency'),
                        const SizedBox(height: 12),
                      ],
                      if (days != null) ...[
                        _offerSection(Icons.calendar_month_rounded, 'مدة الإنجاز', '$days أيام'),
                        const SizedBox(height: 12),
                      ],
                      if (startDate != null || endDate != null)
                        Row(children: [
                          if (startDate != null)
                            Expanded(child: _offerSection(Icons.play_circle_outline, 'تاريخ البدء', startDate.substring(0,10))),
                          if (startDate != null && endDate != null) const SizedBox(width: 10),
                          if (endDate != null)
                            Expanded(child: _offerSection(Icons.stop_circle_outlined, 'تاريخ الانتهاء', endDate.substring(0,10))),
                        ]),
                      if (diagnosis == null && serviceDesc == null && offerText.isNotEmpty) ...[
                        _offerSection(Icons.notes_rounded, 'تفاصيل العرض', offerText),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _acceptOffer(context, offerId, data);
                    },
                    icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
                    label: const Text('تأكيد قبول هذا المهندس', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('إغلاق', style: TextStyle(color: Colors.grey)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _offerSection(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.start, children: [
            Icon(icon, color: const Color(0xFF1E3A8A), size: 16),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.5)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final hasChatId = _chatId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(hasChatId ? "تفاصيل الطلب والتواصل" : "عروض المهندسين المقترحة"),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        bottom: hasChatId
            ? TabBar(
                controller: _tabController,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white60,
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                tabs: const [
                  Tab(icon: Icon(Icons.description_rounded, size: 18), text: 'تفاصيل العرض'),
                  Tab(icon: Icon(Icons.chat_bubble_rounded, size: 18), text: 'المحادثة'),
                ],
              )
            : null,
      ),
      body: hasChatId
          ? TabBarView(
              controller: _tabController!,
              children: [
                // تاب تفاصيل العرض المقبول
                _buildAcceptedOfferTab(_reqData, _assignedEngineerName),
                // تاب المحادثة
                ChatScreen(
                  chatId: _chatId!,
                  otherPartyName: _assignedEngineerName ?? 'المهندس',
                  deviceName: widget.deviceName,
                  isEmbedded: true,
                ),
              ],
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(15),
                  color: Colors.blue[50],
                  width: double.infinity,
                  child: Text("طلبات صيانة: ${widget.deviceName}", textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                Expanded(child: _buildOffersList(_chatId)),
              ],
            ),
    );
  }

  Widget _buildAcceptedOfferTab(Map<String, dynamic> reqData, String? engineerName) {
    final acceptedOfferText = reqData['accepted_offer_text'] ?? '';
    final acceptedAt = reqData['accepted_at'] as Timestamp?;
    final hospitalRejectionNote = reqData['hospital_rejection_note'] as String?;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // بانر المهندس المقبول
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF5D8BF4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                  child: const Icon(Icons.engineering, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('العرض المقبول', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    Text('م. ${engineerName ?? 'المهندس'}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                    if (acceptedAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'قُبل في: ${_formatTimestamp(acceptedAt)}',
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ],
                )),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_circle, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text('مقبول', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  ]),
                ),
              ]),
            ),

            // ملاحظة رفض المستشفى السابقة (إن وجدت)
            if (hospitalRejectionNote != null && hospitalRejectionNote.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange[300]!),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.info_outline, color: Colors.orange[700], size: 18),
                    const SizedBox(width: 8),
                    Text('ملاحظة الرفض السابقة:', style: TextStyle(color: Colors.orange[700], fontWeight: FontWeight.bold, fontSize: 14)),
                  ]),
                  const SizedBox(height: 8),
                  Text(hospitalRejectionNote, style: const TextStyle(fontSize: 13, height: 1.5)),
                ]),
              ),
            ],

            const SizedBox(height: 20),

            // تفاصيل العرض الفني
            const Text('تفاصيل العرض الفني:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
            const SizedBox(height: 12),

            // عرض الحقول المنظمة إن وجدت، وإلا النص الحر
            FutureBuilder<QuerySnapshot>(
              future: FirebaseFirestore.instance
                  .collection('maintenance_requests')
                  .doc(widget.requestId)
                  .collection('offers')
                  .get(),
              builder: (context, offerSnap) {
                if (!offerSnap.hasData || offerSnap.data!.docs.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(acceptedOfferText.isNotEmpty ? acceptedOfferText : 'لا تفاصيل متاحة',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 14, height: 1.6)),
                  );
                }

                // ابحث عن العرض المقبول
                final engineerId = reqData['assigned_engineer_id'];
                final matchingDocs = offerSnap.data!.docs.where((d) => d.id == engineerId).toList();
                if (matchingDocs.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
                    child: Text(acceptedOfferText.isNotEmpty ? acceptedOfferText : 'لا تفاصيل',
                        textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, height: 1.6)),
                  );
                }
                final offerData = matchingDocs.first.data() as Map<String, dynamic>;
                final diagnosis = offerData['diagnosis'] as String?;
                final serviceDesc = offerData['service_description'] as String?;
                final cost = offerData['estimated_cost'];
                final currency = offerData['currency'] ?? 'SAR';
                final days = offerData['estimated_days'];
                final startDate = offerData['start_date'] as String?;
                final endDate = offerData['end_date'] as String?;

                return Column(children: [
                  if (diagnosis != null && diagnosis.isNotEmpty) ...[
                    _offerSection(Icons.medical_services_outlined, 'التشخيص', diagnosis),
                    const SizedBox(height: 10),
                  ],
                  if (serviceDesc != null && serviceDesc.isNotEmpty) ...[
                    _offerSection(Icons.build_circle_outlined, 'وصف الخدمة', serviceDesc),
                    const SizedBox(height: 10),
                  ],
                  if (cost != null) ...[
                    _offerSection(Icons.attach_money_rounded, 'التكلفة التقديرية', '$cost $currency'),
                    const SizedBox(height: 10),
                  ],
                  if (days != null) ...[
                    _offerSection(Icons.calendar_month_rounded, 'مدة الإنجاز', '$days أيام'),
                    const SizedBox(height: 10),
                  ],
                  if (startDate != null || endDate != null)
                    Row(children: [
                      if (startDate != null)
                        Expanded(child: _offerSection(Icons.play_circle_outline, 'تاريخ البدء', startDate.substring(0, 10))),
                      if (startDate != null && endDate != null) const SizedBox(width: 10),
                      if (endDate != null)
                        Expanded(child: _offerSection(Icons.stop_circle_outlined, 'تاريخ الانتهاء', endDate.substring(0, 10))),
                    ]),
                ]);
              },
            ),

            const SizedBox(height: 20),

            // زر التتبع المباشر لخريطة الوصول
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(
                    builder: (context) => LiveTrackingScreen(requestId: widget.requestId, requestData: reqData),
                  ));
                },
                icon: const Icon(Icons.location_on, color: Colors.white),
                label: const Text('تتبع مسار الوصول (مباشر)', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 15),

            // تلميح للتواصل
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue[100]!),
              ),
              child: Row(children: [
                Icon(Icons.chat_bubble_outline, color: Colors.blue[700], size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(
                  'يمكنك التواصل مع المهندس عبر تبويب "المحادثة" أعلاه للتفاوض ومتابعة التفاصيل.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: Colors.blue[800], fontSize: 13, height: 1.5),
                )),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimestamp(Timestamp ts) {
    final d = ts.toDate();
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')} - ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget _buildOffersList(String? chatId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .collection('offers')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.inbox_rounded, size: 80, color: Colors.grey[300]),
              const SizedBox(height: 15),
              const Text("لا توجد عروض مقدمة على هذا الطلب بعد.", style: TextStyle(color: Colors.grey, fontSize: 16)),
            ]),
          );
        }

        final docs = snapshot.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(15),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final engineerId = data['engineer_id'] ?? '';
            final engineerName = data['engineer_name'] ?? 'مهندس';

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('users').doc(engineerId).get(),
              builder: (context, engSnap) {
                final engData = engSnap.hasData && engSnap.data!.exists
                    ? engSnap.data!.data() as Map<String, dynamic>
                    : <String, dynamic>{};
                final imageBase64 = engData['profile_image_base64'] as String?;
                final specialization = engData['specialization'] ?? '';
                final rating = (engData['rating'] ?? 0.0).toDouble();
                final additionalSkills = (engData['additional_skills'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.only(bottom: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFF1E3A8A), width: 2),
                                ),
                                child: CircleAvatar(
                                  radius: 28,
                                  backgroundColor: const Color(0xFF5D8BF4),
                                  backgroundImage: imageBase64 != null
                                      ? MemoryImage(base64Decode(imageBase64))
                                      : null,
                                  child: imageBase64 == null
                                      ? const Icon(Icons.person, color: Colors.white, size: 30)
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("م. $engineerName",
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
                                    if (specialization.isNotEmpty)
                                      Text(specialization, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                    if (additionalSkills.isNotEmpty)
                                      Wrap(
                                        spacing: 4,
                                        children: additionalSkills.map((s) => Text("• $s", style: TextStyle(color: Colors.grey[500], fontSize: 10))).toList(),
                                      ),
                                    if (rating > 0)
                                      Row(children: [
                                        const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                                        const SizedBox(width: 3),
                                        Text(rating.toStringAsFixed(1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      ]),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _showEngineerProfile(context, engineerId, engineerName),
                                icon: const Icon(Icons.person_search_rounded, size: 16),
                                label: const Text("بروفايل", style: TextStyle(fontSize: 12)),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF1E3A8A),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _showOfferDetails(context, docs[index].id, data, engineerName, chatId),
                              icon: const Icon(Icons.visibility_rounded, color: Colors.white),
                              label: const Text("معاينة العرض والتأكيد",
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1E3A8A),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────
// Widget مستقل: شيت العرض + المحادثة بتبويبين
// ─────────────────────────────────────────────────
class _OfferWithChatSheet extends StatefulWidget {
  final String chatId;
  final String engineerName;
  final String deviceName;
  final String? diagnosis;
  final String? serviceDesc;
  final dynamic cost;
  final String currency;
  final dynamic days;
  final String? startDate;
  final String? endDate;
  final String offerText;
  final Widget Function(IconData, String, String) offerSectionBuilder;

  const _OfferWithChatSheet({
    required this.chatId,
    required this.engineerName,
    required this.deviceName,
    this.diagnosis,
    this.serviceDesc,
    this.cost,
    required this.currency,
    this.days,
    this.startDate,
    this.endDate,
    required this.offerText,
    required this.offerSectionBuilder,
  });

  @override
  State<_OfferWithChatSheet> createState() => _OfferWithChatSheetState();
}

class _OfferWithChatSheetState extends State<_OfferWithChatSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: 1);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFF1E3A8A).withOpacity(0.08), shape: BoxShape.circle),
                child: const Icon(Icons.engineering, color: Color(0xFF1E3A8A), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('عرض م.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  Text(widget.engineerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
                ],
              )),
            ]),
          ),
          // TabBar
          TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF1E3A8A),
            unselectedLabelColor: Colors.grey,
            indicatorColor: const Color(0xFF1E3A8A),
            indicatorWeight: 3,
            tabs: const [
              Tab(icon: Icon(Icons.description_outlined, size: 18), text: 'تفاصيل العرض'),
              Tab(icon: Icon(Icons.chat_bubble_outline, size: 18), text: 'التفاوض'),
            ],
          ),
          // TabBarView
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // تاب تفاصيل العرض
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.diagnosis != null && widget.diagnosis!.isNotEmpty) ...[
                          widget.offerSectionBuilder(Icons.medical_services_outlined, 'التشخيص', widget.diagnosis!),
                          const SizedBox(height: 12),
                        ],
                        if (widget.serviceDesc != null && widget.serviceDesc!.isNotEmpty) ...[
                          widget.offerSectionBuilder(Icons.build_circle_outlined, 'وصف الخدمة', widget.serviceDesc!),
                          const SizedBox(height: 12),
                        ],
                        if (widget.cost != null) ...[
                          widget.offerSectionBuilder(Icons.attach_money_rounded, 'التكلفة التقديرية', '${widget.cost} ${widget.currency}'),
                          const SizedBox(height: 12),
                        ],
                        if (widget.days != null) ...[
                          widget.offerSectionBuilder(Icons.calendar_month_rounded, 'مدة الإنجاز', '${widget.days} أيام'),
                          const SizedBox(height: 12),
                        ],
                        if (widget.startDate != null || widget.endDate != null)
                          Row(children: [
                            if (widget.startDate != null)
                              Expanded(child: widget.offerSectionBuilder(Icons.play_circle_outline, 'تاريخ البدء', widget.startDate!.substring(0, 10))),
                            if (widget.startDate != null && widget.endDate != null) const SizedBox(width: 10),
                            if (widget.endDate != null)
                              Expanded(child: widget.offerSectionBuilder(Icons.stop_circle_outlined, 'تاريخ الانتهاء', widget.endDate!.substring(0, 10))),
                          ]),
                        if (widget.diagnosis == null && widget.serviceDesc == null && widget.offerText.isNotEmpty)
                          widget.offerSectionBuilder(Icons.notes_rounded, 'تفاصيل العرض', widget.offerText),
                      ],
                    ),
                  ),
                ),
                // تاب المحادثة
                ChatScreen(
                  chatId: widget.chatId,
                  otherPartyName: widget.engineerName,
                  deviceName: widget.deviceName,
                  isEmbedded: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
