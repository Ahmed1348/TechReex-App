import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/notification_service.dart';

class UpdateStatusScreen extends StatefulWidget {
  final String hospitalName;
  final String deviceName;
  final String requestId;

  const UpdateStatusScreen({
    super.key,
    required this.hospitalName,
    required this.deviceName,
    required this.requestId,
  });

  @override
  State<UpdateStatusScreen> createState() => _UpdateStatusScreenState();
}

class _UpdateStatusScreenState extends State<UpdateStatusScreen> {
  String _selectedStatus = 'in_progress';
  final _notesController = TextEditingController();
  
  // حقول التقرير الفني
  final _diagnosisController = TextEditingController();
  final _actionTakenController = TextEditingController();
  final _partsReplacedController = TextEditingController();
  final _recommendationsController = TextEditingController();
  
  bool _isLoading = false;
  bool _isGeneratingAI = false;

  final Map<String, String> _statusOptions = {
    'in_progress': 'قيد الإصلاح',
    'awaiting_parts': 'بانتظار قطع غيار',
    'completed': 'تم الإصلاح — بانتظار موافقة المستشفى',
    'unrepairable': 'غير قابل للإصلاح',
  };

  @override
  void dispose() {
    _notesController.dispose();
    _diagnosisController.dispose();
    _actionTakenController.dispose();
    _partsReplacedController.dispose();
    _recommendationsController.dispose();
    super.dispose();
  }

  Future<void> _generateAIReport() async {
    setState(() => _isGeneratingAI = true);
    // محاكاة الاتصال بـ API الذكاء الاصطناعي
    await Future.delayed(const Duration(seconds: 3));
    
    setState(() {
      _diagnosisController.text = "تم فحص الجهاز وتبين وجود خلل في بورد التحكم الرئيسي نتيجة تذبذب التيار الكهربائي، مما أدى لعدم استجابة الجهاز للتشغيل.";
      _actionTakenController.text = "تم فك الجهاز واختبار الدوائر الكهربائية، وتحديد القطع التالفة على البورد. تمت إعادة لحام مسارات الطاقة وضبط إعدادات المعايرة الأساسية للتشغيل المثالي.";
      _partsReplacedController.text = "مكثفات طاقة 470uF (عدد 2) - فيوز حماية رئيسي 5A";
      _recommendationsController.text = "يوصى بتركيب منظم جهد كهربائي (Stabilizer) لحماية الجهاز من التذبذبات وتجنب الأعطال المشابهة مستقبلاً.";
      _isGeneratingAI = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✨ تمت كتابة التقرير بمساعدة الذكاء الاصطناعي', textAlign: TextAlign.right), backgroundColor: Colors.purple),
      );
    }
  }

  Future<void> _saveUpdate() async {
    if (_selectedStatus == 'completed' && (_diagnosisController.text.trim().isEmpty || _actionTakenController.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى تعبئة حقلي التشخيص والإجراء المتخذ على الأقل قبل إرسال التقرير', textAlign: TextAlign.right),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;

      if (_selectedStatus == 'completed') {
        // لا نضع حالة completed مباشرة، بل pending_hospital_approval
        await FirebaseFirestore.instance
            .collection('maintenance_requests')
            .doc(widget.requestId)
            .update({
          'status': 'pending_hospital_approval',
          'engineer_notes': 'تم إرفاق التقرير الفني المفصل', // للاحتفاظ بالتوافقية
          'tech_report': {
            'diagnosis': _diagnosisController.text.trim(),
            'action_taken': _actionTakenController.text.trim(),
            'parts_replaced': _partsReplacedController.text.trim(),
            'recommendations': _recommendationsController.text.trim(),
          },
          'updated_at': FieldValue.serverTimestamp(),
          'completion_requested_at': FieldValue.serverTimestamp(),
        });

        // جلب بيانات الطلب لإرسال الإشعار
        final reqDoc = await FirebaseFirestore.instance
            .collection('maintenance_requests')
            .doc(widget.requestId)
            .get();
        final hospitalId = reqDoc.data()?['hospital_id'];
        final engineerDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final engineerName = engineerDoc.data()?['full_name'] ?? 'المهندس';

        if (hospitalId != null) {
          await NotificationService.sendNotification(
            targetUserId: hospitalId,
            title: '🔔 طلب تأكيد اكتمال الصيانة',
            body: 'أفاد م. $engineerName بإتمام صيانة جهاز "${widget.deviceName}". يرجى مراجعة التقرير والموافقة أو الرفض.',
            requestId: widget.requestId,
          );
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ تم إرسال تقرير الإنجاز للمستشفى. بانتظار موافقتهم.', textAlign: TextAlign.right),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 4),
            ),
          );
          Navigator.pop(context);
        }
      } else {
        // حالات أخرى تُحدَّث مباشرةً
        await FirebaseFirestore.instance
            .collection('maintenance_requests')
            .doc(widget.requestId)
            .update({
          'status': _selectedStatus,
          'engineer_notes': _notesController.text.trim(),
          'updated_at': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم تحديث الحالة إلى: ${_statusOptions[_selectedStatus]}', textAlign: TextAlign.right),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ: ${e.toString()}', textAlign: TextAlign.right),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تحديث حالة الجهاز'),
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
              // معلومات الطلب
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('المستشفى: ${widget.hospitalName}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A))),
                    const SizedBox(height: 5),
                    Text('الجهاز: ${widget.deviceName}',
                        style: const TextStyle(color: Colors.blueGrey, fontSize: 14)),
                  ],
                ),
              ),
              const SizedBox(height: 25),

              const Text('اختر الحالة الجديدة للجهاز:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _selectedStatus,
                isExpanded: true,
                onChanged: (val) => setState(() => _selectedStatus = val!),
                items: _statusOptions.entries.map((e) {
                  return DropdownMenuItem<String>(
                    value: e.key,
                    child: Text(e.value, textAlign: TextAlign.right),
                  );
                }).toList(),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
              ),

              // تنبيه خاص عند اختيار "مكتمل"
              if (_selectedStatus == 'completed') ...[
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green[300]!),
                  ),
                  child: Row(children: [
                    const Icon(Icons.info_outline, color: Colors.green, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'سيتم إرسال التقرير للمستشفى لمراجعته والموافقة على إتمام الصيانة.',
                        style: TextStyle(color: Colors.green[800], fontSize: 13),
                      ),
                    ),
                  ]),
                ),
              ],

              const SizedBox(height: 25),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_selectedStatus == 'completed')
                    TextButton.icon(
                      onPressed: _isGeneratingAI ? null : _generateAIReport,
                      icon: _isGeneratingAI 
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) 
                        : const Icon(Icons.auto_awesome, color: Colors.purple, size: 18),
                      label: Text(
                        _isGeneratingAI ? 'جاري التوليد...' : 'مساعدة AI ✨',
                        style: const TextStyle(color: Colors.purple, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.purple.withOpacity(0.1),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                    )
                  else
                    const SizedBox(),
                  Text(
                    _selectedStatus == 'completed'
                        ? 'التقرير الفني لإتمام الصيانة'
                        : 'ملاحظات الصيانة:',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              
              if (_selectedStatus == 'completed') ...[
                _buildTechField('التشخيص الفني النهائي:*', _diagnosisController, 'اشرح طبيعة المشكلة وسبب العطل...', 3),
                const SizedBox(height: 12),
                _buildTechField('الإجراءات المتخذة للصيانة:*', _actionTakenController, 'ماذا فعلت لإصلاح الجهاز؟...', 3),
                const SizedBox(height: 12),
                _buildTechField('القطع المستبدلة (إن وجدت):', _partsReplacedController, 'اذكر القطع التي تم تغييرها وكميتها...', 2),
                const SizedBox(height: 12),
                _buildTechField('توصيات للحفاظ على الجهاز:', _recommendationsController, 'أي نصائح يفضل أن يتبعها المستشفى لاحقاً...', 2),
              ] else ...[
                TextField(
                  controller: _notesController,
                  maxLines: 5,
                  textAlign: TextAlign.start,
                  decoration: InputDecoration(
                    hintText: 'اكتب ما تم إنجازه أو أي ملاحظة تود حفظها...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 2),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed: _saveUpdate,
                        icon: Icon(
                          _selectedStatus == 'completed' ? Icons.send_rounded : Icons.save_rounded,
                          color: Colors.white,
                        ),
                        label: Text(
                          _selectedStatus == 'completed' ? 'إرسال التقرير للمستشفى' : 'حفظ التحديث',
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _selectedStatus == 'completed' ? Colors.green[700] : const Color(0xFF1E3A8A),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTechField(String label, TextEditingController controller, String hint, int lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(label, style: const TextStyle(color: Color(0xFF1E3A8A), fontSize: 13, fontWeight: FontWeight.w600)),
        ),
        TextField(
          controller: controller,
          maxLines: lines,
          textAlign: TextAlign.start,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(fontSize: 12, color: Colors.grey[400]),
            filled: true,
            fillColor: Colors.grey[50],
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.black12)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Colors.black12)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}