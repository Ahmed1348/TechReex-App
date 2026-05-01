import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import '../update_status_screen.dart';
import '../../chat/chat_screen.dart';
import '../active_trip_screen.dart';

class TasksTab extends StatefulWidget {
  const TasksTab({super.key});

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedStatus;

  final List<String> _statuses = ['الكل', 'قيد الإصلاح', 'بانتظار قطع غيار', 'بانتظار موافقة المستشفى', 'تم الإصلاح بنجاح', 'غير قابل للإصلاح'];

  late Stream<DocumentSnapshot> _userStream;
  late Stream<QuerySnapshot> _tasksStream;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _userStream = FirebaseFirestore.instance.collection('users').doc(uid).snapshots();
    _tasksStream = FirebaseFirestore.instance
        .collection('maintenance_requests')
        .where('assigned_engineer_id', isEqualTo: uid)
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'in_progress': return Colors.orange;
      case 'awaiting_parts': return Colors.purple;
      case 'pending_hospital_approval': return Colors.blue[700]!;
      case 'completed': return Colors.green;
      case 'unrepairable': return Colors.red;
      default: return Colors.grey;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'in_progress': return Icons.build_circle_outlined;
      case 'awaiting_parts': return Icons.hourglass_top_rounded;
      case 'pending_hospital_approval': return Icons.pending_actions_rounded;
      case 'completed': return Icons.check_circle_rounded;
      case 'unrepairable': return Icons.cancel_rounded;
      default: return Icons.info_outline;
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'in_progress': return 'قيد الإصلاح';
      case 'awaiting_parts': return 'بانتظار قطع غيار';
      case 'pending_hospital_approval': return '⏳ بانتظار موافقة المستشفى';
      case 'completed': return 'تم الإصلاح بنجاح';
      case 'unrepairable': return 'غير قابل للإصلاح';
      default: return status;
    }
  }

  String _statusArToEn(String ar) {
    switch (ar) {
      case 'قيد الإصلاح': return 'in_progress';
      case 'بانتظار قطع غيار': return 'awaiting_parts';
      case 'بانتظار موافقة المستشفى': return 'pending_hospital_approval';
      case 'تم الإصلاح بنجاح': return 'completed';
      case 'غير قابل للإصلاح': return 'unrepairable';
      default: return '';
    }
  }

  String _getPlaceholderImage(String deviceName, String department) {
    return 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(deviceName)}&color=FFFFFF&background=1E3A8A&size=300';
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<DocumentSnapshot>(
      stream: _userStream,
      builder: (context, userSnap) {
        if (userSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final userData = userSnap.data?.data() as Map<String, dynamic>?;
        final userStatus = userData?['status'] ?? '';

        // تمت إزالة شاشة القفل بناءً على طلبك للسماح للمستخدم باستعراض الواجهات

        return Column(
          children: [
        // شريط البحث والفلاتر
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(15, 15, 15, 5),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم المستشفى أو الجهاز...',
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF1E3A8A)),
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _selectedStatus,
                  hint: const Text('تصفية حسب الحالة', style: TextStyle(fontSize: 13)),
                  items: _statuses.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: (val) => setState(() => _selectedStatus = val),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ),

        // قائمة المهام
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _tasksStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text("خطأ في التحميل: ${snapshot.error}"));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.task_alt, size: 80, color: Colors.grey[300]),
                    const SizedBox(height: 15),
                    Text("لا توجد مهام مسندة إليك بعد", style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                  ]),
                );
              }

              // local filter
              var docs = snapshot.data!.docs.toList();
              docs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final hospital = (data['hospital_name'] ?? '').toString().toLowerCase();
                final device = (data['device_name'] ?? '').toString().toLowerCase();
                final status = data['status'] ?? '';
                final statusEnFilter = _selectedStatus != null && _selectedStatus != 'الكل' ? _statusArToEn(_selectedStatus!) : '';

                if (_searchQuery.isNotEmpty && !hospital.contains(_searchQuery) && !device.contains(_searchQuery)) return false;
                if (statusEnFilter.isNotEmpty && status != statusEnFilter) return false;
                return true;
              }).toList();

              if (docs.isEmpty) {
                return const Center(child: Text("لم يتم العثور على نتائج مطابقة"));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(15),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final status = data['status'] ?? 'in_progress';
                  final serviceType = data['service_type'] ?? 'صيانة وإصلاح';
                  final color = _statusColor(status);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(0.35),
                          blurRadius: 25, 
                          offset: const Offset(0, 10)
                        )
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: data['device_image_base64'] != null || data['fault_image_base64'] != null
                                ? Image.memory(
                                    base64Decode(data['device_image_base64'] ?? data['fault_image_base64']),
                                    fit: BoxFit.cover,
                                  )
                                : Image.network(
                                    data['device_image_url'] ?? data['fault_image_url'] ?? _getPlaceholderImage(data['device_name'] ?? 'جهاز', data['device_department'] ?? ''),
                                    fit: BoxFit.cover,
                                  ),
                          ),
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    color.withOpacity(0.4),
                                    color.withOpacity(0.85),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(_statusIcon(status), size: 14, color: color),
                                          const SizedBox(width: 4),
                                          Text(
                                            _statusText(status), 
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Text(data['hospital_name'] ?? 'مستشفى', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                                        if (data['hospital_logo_url'] != null) ...[
                                          const SizedBox(width: 8),
                                          CircleAvatar(
                                            radius: 14,
                                            backgroundImage: CachedNetworkImageProvider(data['hospital_logo_url']),
                                            backgroundColor: Colors.transparent,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        data['device_name'] ?? 'جهاز',
                                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, height: 1.3),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          if (serviceType != 'صيانة وإصلاح أعطال' && serviceType != 'صيانة وإصلاح')
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(color: const Color(0xFF8B5CF6).withOpacity(0.9), borderRadius: BorderRadius.circular(8)),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.miscellaneous_services_rounded, color: Colors.white, size: 16),
                                                  const SizedBox(width: 6),
                                                  Text(serviceType, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        data['description'] ?? '', 
                                        style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.3),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                
                                if (status != 'completed') ...[
                                  const Divider(height: 16, color: Colors.white24),

                                  // بانر انتظار موافقة المستشفى
                                  if (status == 'pending_hospital_approval') ...
                                    [
                                      Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: Colors.white.withOpacity(0.3)),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                'تم إرسال تقرير الإنجاز. بانتظار مراجعة المستشفى والموافقة.',
                                                textAlign: TextAlign.right,
                                                style: TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                                              ),
                                            ),
                                            SizedBox(width: 8),
                                            Icon(Icons.pending_actions_rounded, color: Colors.white, size: 18),
                                          ],
                                        ),
                                      ),
                                    ],

                                  // بانر ملاحظة رفض المستشفى
                                  if (data['hospital_rejection_note'] != null &&
                                      (data['hospital_rejection_note'] as String).isNotEmpty &&
                                      status == 'in_progress') ...
                                    [
                                      Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            const Row(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text('ملاحظة المستشفى:', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                                SizedBox(width: 6),
                                                Icon(Icons.warning_amber_rounded, color: Colors.white, size: 16),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              data['hospital_rejection_note'] as String,
                                              textAlign: TextAlign.right,
                                              style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],

                                  if (status == 'in_progress') ...[
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: () {
                                          if (userStatus != 'active') {
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("عذراً، يجب تفعيل حسابك أولاً", textAlign: TextAlign.right), backgroundColor: Colors.orange));
                                            return;
                                          }
                                          Navigator.push(context, MaterialPageRoute(
                                            builder: (context) => ActiveTripScreen(requestId: doc.id, requestData: data),
                                          ));
                                        },
                                        icon: Icon(Icons.location_on, color: color, size: 18),
                                        label: const Text('بدء الرحلة ومشاركة الموقع', style: TextStyle(fontWeight: FontWeight.bold)),
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor: color,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                            elevation: 0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],

                                  Row(children: [
                                    if (data['chat_id'] != null)
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () {
                                            if (userStatus != 'active') {
                                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("عذراً، يجب تفعيل حسابك أولاً", textAlign: TextAlign.right), backgroundColor: Colors.orange));
                                              return;
                                            }
                                            showModalBottomSheet(
                                              context: context,
                                              isScrollControlled: true,
                                              useSafeArea: true,
                                              backgroundColor: Colors.transparent,
                                              builder: (context) => ClipRRect(
                                                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                                                child: SizedBox(
                                                  height: MediaQuery.of(context).size.height * 0.85,
                                                  child: ChatScreen(
                                                    chatId: data['chat_id'],
                                                    otherPartyName: data['hospital_name'] ?? 'المستشفى',
                                                    deviceName: data['device_name'] ?? '',
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                          icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                                          label: const Text("المحادثة"),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white.withOpacity(0.2),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            elevation: 0,
                                          ),
                                        ),
                                      ),
                                    if (data['chat_id'] != null && status != 'pending_hospital_approval')
                                      const SizedBox(width: 10),
                                    if (status != 'pending_hospital_approval')
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: () {
                                            if (userStatus != 'active') {
                                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("عذراً، يجب تفعيل حسابك أولاً", textAlign: TextAlign.right), backgroundColor: Colors.orange));
                                              return;
                                            }
                                            Navigator.push(context, MaterialPageRoute(
                                              builder: (context) => UpdateStatusScreen(
                                                hospitalName: data['hospital_name'] ?? '',
                                                deviceName: data['device_name'] ?? '',
                                                requestId: doc.id,
                                              ),
                                            ));
                                          },
                                          icon: const Icon(Icons.edit_note, size: 18),
                                          label: const Text("تحديث الحالة"),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white.withOpacity(0.2),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            elevation: 0,
                                          ),
                                        ),
                                      ),
                                  ]),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
      },
    );
  }
}