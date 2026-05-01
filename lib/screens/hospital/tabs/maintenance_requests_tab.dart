import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import '../create_maintenance_request.dart';
import '../request_offers_screen.dart';
import '../completion_review_screen.dart';
import '../request_routing_dialog.dart';

class MaintenanceRequestsTab extends StatefulWidget {
  const MaintenanceRequestsTab({super.key});

  @override
  State<MaintenanceRequestsTab> createState() => _MaintenanceRequestsTabState();
}

class _MaintenanceRequestsTabState extends State<MaintenanceRequestsTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedStatus;
  String? _selectedPriority;

  final List<String> _statuses = [
    'الكل',
    'مفتوح (لا يوجد عروض)',
    'مفتوح (يوجد عروض)',
    'قيد الإصلاح',
    'بانتظار مراجعتك',
    'مكتمل'
  ];

  final List<String> _priorities = [
    'الكل',
    'عالية',
    'متوسطة',
    'منخفضة'
  ];

  late Stream<QuerySnapshot> _requestsStream;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _requestsStream = FirebaseFirestore.instance
        .collection('maintenance_requests')
        .where('hospital_id', isEqualTo: uid)
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Color _statusColor(String status, {bool hasOffers = false}) {
    switch (status) {
      case 'open': return hasOffers ? Colors.deepOrange : const Color(0xFF5D8BF4); // Orange if offers, else Blue
      case 'in_progress': return Colors.orange;
      case 'pending_hospital_approval': return Colors.purple;
      case 'completed': return const Color(0xFF2EBA8A); // Green
      default: return Colors.grey;
    }
  }

  String _statusText(String status, {bool hasOffers = false}) {
    switch (status) {
      case 'open': return hasOffers ? '🟢 مفتوح - يوجد عروض جاهزة' : 'مفتوح - بانتظار مهندس';
      case 'in_progress': return 'قيد الإصلاح';
      case 'pending_hospital_approval': return '⏳ بانتظار مراجعتك';
      case 'completed': return 'مكتمل';
      default: return status;
    }
  }

  String _statusEnToAr(String status, {bool hasOffers = false}) {
    switch (status) {
      case 'open': return hasOffers ? 'مفتوح (يوجد عروض)' : 'مفتوح (لا يوجد عروض)';
      case 'in_progress': return 'قيد الإصلاح';
      case 'pending_hospital_approval': return 'بانتظار مراجعتك';
      case 'completed': return 'مكتمل';
      default: return 'الكل';
    }
  }

  Color _priorityColor(String? priority) {
    switch (priority) {
      case 'عالية': return Colors.red[700]!;
      case 'متوسطة': return Colors.orange[700]!;
      case 'منخفضة': return Colors.green[700]!;
      default: return Colors.grey[700]!;
    }
  }

  String _priorityLabel(String? priority) {
    if (priority == null || priority.isEmpty) return 'غير محددة';
    return priority;
  }

  String _getPlaceholderImage(String name, String department) {
    name = name.toLowerCase();
    department = department.toLowerCase();
    
    if (name.contains('x-ray') || name.contains('xray') || name.contains('أشعة') || department.contains('أشعة')) {
      return 'https://images.unsplash.com/photo-1530497610245-94d3c16cda28?q=80&w=600&auto=format&fit=crop'; // Radiology
    } else if (name.contains('blood') || name.contains('دم') || name.contains('analyzer') || department.contains('مختبر') || department.contains('lab')) {
      return 'https://images.unsplash.com/photo-1579154204601-01588f351e67?q=80&w=600&auto=format&fit=crop'; // Lab equipment
    } else if (name.contains('monitor') || name.contains('مراقب') || name.contains('نبض') || department.contains('عناية') || department.contains('icu')) {
      return 'https://images.unsplash.com/photo-1519494026892-80bbd2d6fd0d?q=80&w=600&auto=format&fit=crop'; // Monitor
    } else if (name.contains('ventilator') || name.contains('تنفس')) {
      return 'https://images.unsplash.com/photo-1583324113626-70df0f4deaab?q=80&w=600&auto=format&fit=crop'; // Ventilator
    } else if (name.contains('mri') || name.contains('رنين')) {
      return 'https://images.unsplash.com/photo-1559757175-5700dde675bc?q=80&w=600&auto=format&fit=crop'; // MRI Machine
    } else if (name.contains('ultrasound') || name.contains('موجات صوتية') || name.contains('تراساوند')) {
      return 'https://images.unsplash.com/photo-1576091160550-2173dba999ef?q=80&w=600&auto=format&fit=crop'; // Ultrasound
    } else if (department.contains('عمليات')) {
      return 'https://images.unsplash.com/photo-1551076805-e1869043e560?q=80&w=600&auto=format&fit=crop'; // Surgery lights
    }
    
    // Default medical/maintenance generic
    return 'https://images.unsplash.com/photo-1581594693702-fbdc51b2763b?q=80&w=600&auto=format&fit=crop'; 
  }

  Future<void> _deleteRequest(BuildContext context, String docId, String deviceName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف طلب الصيانة', textAlign: TextAlign.right),
        content: Text('هل أنت متأكد من حذف طلب "$deviceName"?\nلا يمكن التراجع عن هذا الإجراء.', textAlign: TextAlign.right),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(docId).delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حذف طلب صيانة "$deviceName"'), backgroundColor: Colors.red[700]));
      }
    }
  }

  void _showRequestOptions(BuildContext context, String docId, String deviceName, String status) {
    // لا يمكن حذف طلب قيد التنفيذ أو مكتمل
    final canDelete = status == 'open';
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
              child: Text(deviceName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), textAlign: TextAlign.center),
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.delete_rounded, color: canDelete ? Colors.red : Colors.grey),
              title: Text('حذف الطلب', style: TextStyle(color: canDelete ? Colors.red : Colors.grey), textAlign: TextAlign.right),
              subtitle: canDelete ? null : const Text('لا يمكن حذف طلب قيد التنفيذ أو مكتمل', style: TextStyle(fontSize: 11, color: Colors.grey)),
              onTap: canDelete ? () {
                Navigator.pop(ctx);
                _deleteRequest(context, docId, deviceName);
              } : null,
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Column(
        children: [
          // Filter & Search bar
          Container(
            padding: const EdgeInsets.fromLTRB(15, 15, 15, 5),
            color: Colors.white,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: "ابحث باسم الجهاز أو العطل...",
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF1E3A8A)),
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 10),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _selectedStatus,
                          hint: const Text('الحالة', style: TextStyle(fontSize: 13)),
                          items: _statuses.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13)))).toList(),
                          onChanged: (val) => setState(() => _selectedStatus = val),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                       Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _selectedPriority,
                          hint: const Text('الأولوية', style: TextStyle(fontSize: 13)),
                          items: _priorities.map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 13)))).toList(),
                          onChanged: (val) => setState(() => _selectedPriority = val),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Requests List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _requestsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.assignment_late_outlined, size: 80, color: Colors.grey[300]),
                        const SizedBox(height: 20),
                        Text("لا توجد طلبات صيانة حالية", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                        const SizedBox(height: 10),
                        Text("اضغط + لإنشاء طلب صيانة جديد", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  );
                }

                var docs = snapshot.data!.docs.toList();
                
                // Locally sort
                docs.sort((a, b) {
                  final Map<String, dynamic> dataA = a.data() as Map<String, dynamic>;
                  final Map<String, dynamic> dataB = b.data() as Map<String, dynamic>;
                  final t1 = dataA['created_at'] as Timestamp?;
                  final t2 = dataB['created_at'] as Timestamp?;
                  if (t1 == null && t2 == null) return 0;
                  if (t1 == null) return 1;
                  if (t2 == null) return -1;
                  return t2.compareTo(t1);
                });

                // Apply Filters
                docs = docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final deviceName = (data['device_name'] ?? '').toString().toLowerCase();
                  final faultType = (data['fault_type'] ?? '').toString().toLowerCase();
                  final priority = data['priority'] ?? '';
                  final statusRaw = data['status'] ?? 'open';
                  final hasOffers = data['has_offers'] == true;
                  final statusAr = _statusEnToAr(statusRaw, hasOffers: hasOffers);

                  // Search logic
                  if (_searchQuery.isNotEmpty && !deviceName.contains(_searchQuery) && !faultType.contains(_searchQuery)) {
                    return false;
                  }

                  // Priority logic
                  if (_selectedPriority != null && _selectedPriority != 'الكل' && priority != _selectedPriority) {
                    return false;
                  }

                  // Status logic
                  if (_selectedStatus != null && _selectedStatus != 'الكل' && statusAr != _selectedStatus) {
                    return false;
                  }

                  return true;
                }).toList();

                if (docs.isEmpty) {
                  return const Center(child: Text("لم يتم العثور على طلبات صيانة مطابقة"));
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(top: 15, bottom: 90, left: 15, right: 15),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    
                    final status = data['status'] ?? 'open';
                    final hasOffers = data['has_offers'] == true;
                    final color = _statusColor(status, hasOffers: hasOffers);
                    final deviceName = data['device_name'] ?? 'جهاز غير معروف';
                    final description = data['description'] ?? 'لا يوجد وصف متاح';
                    final faultType = data['fault_type'] ?? 'غير محدد';
                    final serviceType = data['service_type'] ?? 'صيانة وإصلاح';
                    final priority = data['priority'] as String?;
                    final assignedEngineer = data['assigned_engineer_name'];

                    return GestureDetector(
                      onTap: () {
                        final rType = data['request_type'] ?? 'Public_Market';
                        final status = data['status'] ?? 'open';

                        if (rType == 'Pending_Admin') {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => RequestRoutingDialog(
                              requestId: docs[index].id,
                              requestData: data,
                            ),
                          );
                          return;
                        }

                        // عند انتظار مراجعة المستشفى → فتح شاشة المراجعة
                        if (status == 'pending_hospital_approval') {
                          Navigator.push(context, MaterialPageRoute(
                            builder: (context) => CompletionReviewScreen(
                              requestId: docs[index].id,
                              requestData: data,
                            ),
                          ));
                          return;
                        }

                        // دائماً نفتح صفحة العروض التي تحتوي على المحادثة
                        Navigator.push(context, MaterialPageRoute(
                          builder: (context) => RequestOffersScreen(
                            requestId: docs[index].id,
                            deviceName: data['device_name'] ?? '',
                          ),
                        ));
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 25),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: _priorityColor(priority).withOpacity(0.35),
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
                                        data['device_image_url'] ?? data['fault_image_url'] ?? _getPlaceholderImage(deviceName, data['device_department'] ?? ''),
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
                                        _priorityColor(priority).withOpacity(0.4),
                                        _priorityColor(priority).withOpacity(0.85),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(15),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                              Icon(Icons.flag, size: 14, color: _priorityColor(priority)),
                                              const SizedBox(width: 4),
                                              Text(
                                                "أولوية ${_priorityLabel(priority)}", 
                                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _priorityColor(priority))
                                              ),
                                            ],
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () => _showRequestOptions(context, docs[index].id, deviceName, status),
                                          child: Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withOpacity(0.55),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.more_vert, color: Colors.white, size: 20),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 35),
                                    Directionality(
                                      textDirection: TextDirection.rtl,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            deviceName,
                                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, height: 1.3),
                                          ),
                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: color.withOpacity(0.9),
                                                  borderRadius: BorderRadius.circular(8),
                                                  boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))],
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(status == 'open' ? Icons.new_releases_rounded : (status == 'in_progress' ? Icons.build_circle_outlined : Icons.check_circle_outline), color: Colors.white, size: 16),
                                                    const SizedBox(width: 6),
                                                    Text(_statusText(status, hasOffers: hasOffers), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                                  ],
                                                ),
                                              ),
                                              if (serviceType != 'صيانة وإصلاح أعطال') ...[
                                                const SizedBox(width: 8),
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
                                            ],
                                          ),
                                          if (faultType != 'لا يوجد' && faultType.isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            Container(
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withOpacity(0.4),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: Colors.white.withOpacity(0.1)),
                                              ),
                                              child: Row(
                                                children: [
                                                  Icon(serviceType == 'توفير قطع الغيار' ? Icons.extension_rounded : Icons.warning_rounded, color: Colors.orange[400], size: 18),
                                                  const SizedBox(width: 8),
                                                  Text(serviceType == 'توفير قطع الغيار' ? "القطعة:" : "العطل:", style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      faultType,
                                                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 12),
                                          Text(
                                            description, 
                                            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (assignedEngineer != null) ...[
                                            const SizedBox(height: 12),
                                            const Divider(color: Colors.white24, height: 1),
                                            const SizedBox(height: 10),
                                            Row(
                                              children: [
                                                const Icon(Icons.engineering_rounded, color: Color(0xFF5D8BF4), size: 16),
                                                const SizedBox(width: 8),
                                                Text(
                                                  "المهندس المعين: ", 
                                                  style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)
                                                ),
                                                Text(
                                                  assignedEngineer, 
                                                  style: const TextStyle(color: Color(0xFF5D8BF4), fontWeight: FontWeight.bold, fontSize: 13)
                                                ),
                                              ],
                                            ),
                                          ]
                                        ],
                                      ),
                                    ),
                                  ],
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
            ),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 90),
        child: FloatingActionButton.extended(
          onPressed: () async {
          final uid = FirebaseAuth.instance.currentUser!.uid;
          final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
          if (doc.exists) {
            final status = doc.data()?['status'];
            if (status != 'active') {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('عذراً، حسابك غير مفعل. يرجى استكمال الوثائق وانتظار الموافقة.', textAlign: TextAlign.right), backgroundColor: Colors.orange),
                );
              }
              return;
            }
          }
          if (context.mounted) {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const CreateMaintenanceRequestScreen()));
          }
        },
        label: const Text("طلب صيانة جديد", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.add, color: Colors.white),
          backgroundColor: const Color(0xFF1E3A8A),
        ),
      ),
    );
  }
}