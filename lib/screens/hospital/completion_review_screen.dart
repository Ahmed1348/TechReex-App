import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/notification_service.dart';

class CompletionReviewScreen extends StatefulWidget {
  final String requestId;
  final Map<String, dynamic> requestData;

  const CompletionReviewScreen({
    super.key,
    required this.requestId,
    required this.requestData,
  });

  @override
  State<CompletionReviewScreen> createState() => _CompletionReviewScreenState();
}

class _CompletionReviewScreenState extends State<CompletionReviewScreen> {
  final _rejectionController = TextEditingController();
  bool _isLoading = false;

  Future<void> _approveCompletion() async {
    setState(() => _isLoading = true);
    try {
      final engineerId = widget.requestData['assigned_engineer_id'];
      final deviceName = widget.requestData['device_name'] ?? '';
      final hospitalId = widget.requestData['hospital_id'];

      // تحديث حالة الطلب إلى مكتمل
      await FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .update({
        'status': 'completed',
        'completed_at': FieldValue.serverTimestamp(),
        'hospital_approved': true,
      });

      // تحديث حالة الجهاز ليصبح "يعمل"
      if (hospitalId != null) {
        final deviceQuery = await FirebaseFirestore.instance
            .collection('devices')
            .where('hospital_id', isEqualTo: hospitalId)
            .where('name', isEqualTo: deviceName)
            .get();
        for (var doc in deviceQuery.docs) {
          await doc.reference.update({'status': 'working'});
        }
      }

      // إشعار للمهندس بالموافقة
      if (engineerId != null) {
        await NotificationService.sendNotification(
          targetUserId: engineerId,
          title: '✅ تمت الموافقة على إتمام الصيانة',
          body: 'وافقت المستشفى على تقريرك. تم إغلاق طلب صيانة "$deviceName" بنجاح.',
          requestId: widget.requestId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ تمت الموافقة على الصيانة وإغلاق الطلب بنجاح', textAlign: TextAlign.right),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
        _showRatingDialog(engineerId, widget.requestData['assigned_engineer_name'] ?? 'المهندس');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e', textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showRatingDialog(String? engineerId, String engineerName) {
    if (engineerId == null) {
      Navigator.pop(context);
      return;
    }
    
    int selectedStars = 5;
    final commentController = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 20, left: 20, right: 20,
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded, color: Colors.green, size: 50),
                    const SizedBox(height: 10),
                    Text('تم إغلاق طلب الصيانة!', style: TextStyle(fontSize: 16, color: Colors.green[800], fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    Text('تقييم م. $engineerName', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                    const SizedBox(height: 10),
                    const Text('كيف كانت تجربتك في التعامل مع المهندس؟', style: TextStyle(fontSize: 14)),
                    const SizedBox(height: 15),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        return IconButton(
                          icon: Icon(
                            index < selectedStars ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: Colors.orange,
                            size: 40,
                          ),
                          onPressed: () {
                            setModalState(() => selectedStars = index + 1);
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: commentController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'أضف تعليقاً (اختياري)...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        filled: true,
                        fillColor: Colors.grey[100],
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: isSubmitting ? null : () async {
                          setModalState(() => isSubmitting = true);
                          try {
                            final engRef = FirebaseFirestore.instance.collection('users').doc(engineerId);
                            
                            await FirebaseFirestore.instance.runTransaction((transaction) async {
                              final engSnap = await transaction.get(engRef);
                              if (engSnap.exists) {
                                final currentRating = (engSnap.data()?['rating'] ?? 0.0) as num;
                                final currentCount = (engSnap.data()?['rating_count'] ?? 0) as num;
                                
                                final newCount = currentCount + 1;
                                final newAvg = ((currentRating * currentCount) + selectedStars) / newCount;
                                
                                transaction.update(engRef, {
                                  'rating': newAvg.toDouble(),
                                  'rating_count': newCount,
                                });
                              }
                            });

                            await engRef.collection('reviews').add({
                              'stars': selectedStars,
                              'comment': commentController.text.trim(),
                              'request_id': widget.requestId,
                              'hospital_id': widget.requestData['hospital_id'],
                              'created_at': FieldValue.serverTimestamp(),
                            });
                          } catch(e) {
                            debugPrint('Error saving rating: $e');
                          }
                          
                          if (mounted) {
                            Navigator.pop(ctx);
                            Navigator.pop(this.context);
                          }
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5D8BF4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        child: isSubmitting 
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text('إرسال التقييم', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: isSubmitting ? null : () {
                        Navigator.pop(ctx);
                        Navigator.pop(this.context);
                      },
                      child: const Text('تخطي', style: TextStyle(color: Colors.grey)),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            );
          }
        );
      }
    );
  }

  Future<void> _rejectCompletion() async {
    if (_rejectionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى كتابة سبب الرفض أو الملاحظة للمهندس', textAlign: TextAlign.right),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final engineerId = widget.requestData['assigned_engineer_id'];
      final deviceName = widget.requestData['device_name'] ?? '';

      // إعادة الحالة إلى in_progress مع ملاحظة الرفض
      await FirebaseFirestore.instance
          .collection('maintenance_requests')
          .doc(widget.requestId)
          .update({
        'status': 'in_progress',
        'hospital_rejection_note': _rejectionController.text.trim(),
        'hospital_approved': false,
        'rejection_at': FieldValue.serverTimestamp(),
      });

      // إشعار للمهندس بالرفض مع السبب
      if (engineerId != null) {
        await NotificationService.sendNotification(
          targetUserId: engineerId,
          title: '⚠️ تم رفض تقرير الإتمام',
          body: 'رفضت المستشفى إغلاق طلب "$deviceName". السبب: ${_rejectionController.text.trim()}',
          requestId: widget.requestId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم إرسال ملاحظات الرفض للمهندس. الطلب عاد إلى "قيد الإصلاح"', textAlign: TextAlign.right),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 4),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ: $e', textAlign: TextAlign.right), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _rejectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.requestData;
    final engineerName = data['assigned_engineer_name'] ?? 'المهندس';
    final deviceName = data['device_name'] ?? '';
    final engineerNotes = data['engineer_notes'] ?? 'لم يتم كتابة تقرير';
    final techReport = data['tech_report'] as Map<String, dynamic>?;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('مراجعة تقرير الصيانة'),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // بانر الإشعار
              Container(
                width: double.infinity,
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
                    child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('طلب تأكيد اكتمال الصيانة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text('أفاد م. $engineerName بإتمام صيانة جهاز "$deviceName"',
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  )),
                ]),
              ),

              const SizedBox(height: 20),

              // تقرير المهندس
              const Text('التقرير الفني لإتمام الصيانة:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey[200]!),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.engineering, color: Color(0xFF5D8BF4), size: 20),
                    const SizedBox(width: 8),
                    Text('م. $engineerName', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                  ]),
                  const Divider(height: 20),
                  if (techReport != null) ...[
                    if ((techReport['diagnosis'] ?? '').isNotEmpty)
                      _buildTechSection(Icons.medical_services_outlined, 'التشخيص الفني:', techReport['diagnosis']),
                    if ((techReport['action_taken'] ?? '').isNotEmpty)
                      _buildTechSection(Icons.build_circle_outlined, 'الإجراء المتخذ للصيانة:', techReport['action_taken']),
                    if ((techReport['parts_replaced'] ?? '').isNotEmpty)
                      _buildTechSection(Icons.settings_input_component_outlined, 'القطع المستبدلة:', techReport['parts_replaced']),
                    if ((techReport['recommendations'] ?? '').isNotEmpty)
                      _buildTechSection(Icons.lightbulb_outline_rounded, 'توصيات للمحافظة على الجهاز:', techReport['recommendations']),
                  ] else
                    Text(engineerNotes, style: const TextStyle(fontSize: 14, height: 1.7, color: Colors.black87)),
                ]),
              ),

              const SizedBox(height: 25),
              const Divider(),
              const SizedBox(height: 15),

              // قرار المستشفى
              const Text('قرار المستشفى:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
              const SizedBox(height: 15),

              // زر الموافقة
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('تأكيد الموافقة', textAlign: TextAlign.right),
                        content: Text('هل تؤكد أن الجهاز "$deviceName" تم إصلاحه وإعادته للعمل؟', textAlign: TextAlign.right),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                            child: const Text('نعم، تمت الصيانة', style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) _approveCompletion();
                  },
                  icon: const Icon(Icons.check_circle_rounded, color: Colors.white),
                  label: const Text('الموافقة على إتمام الصيانة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),

              const SizedBox(height: 15),

              // قسم الرفض
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.cancel_rounded, color: Colors.red[700], size: 20),
                    const SizedBox(width: 8),
                    Text('رفض وإعادة للمهندس:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red[700], fontSize: 15)),
                  ]),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _rejectionController,
                    maxLines: 3,
                    textAlign: TextAlign.right,
                    decoration: InputDecoration(
                      hintText: 'اكتب سبب الرفض أو الملاحظة التي ستُرسل للمهندس...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.red[400]!, width: 2),
                      ),
                      fillColor: Colors.white,
                      filled: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : _rejectCompletion,
                      icon: Icon(Icons.send_rounded, color: Colors.red[700]),
                      label: Text('إرسال الرفض للمهندس', style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.red[400]!),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ]),
              ),

              if (_isLoading) ...[
                const SizedBox(height: 20),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTechSection(IconData icon, String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: const Color(0xFF5D8BF4)),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A), fontSize: 13)),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey[200]!)),
            child: Text(content, style: const TextStyle(fontSize: 13, height: 1.6, color: Colors.black87)),
          ),
        ],
      ),
    );
  }
}
