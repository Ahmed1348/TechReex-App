import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import '../add_device_screen.dart';
import '../edit_device_screen.dart';
import '../device_details_screen.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../ai_assistant_screen.dart'; 

class DevicesTab extends StatefulWidget {
  const DevicesTab({super.key});

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedDepartment;
  String? _selectedStatus;

  final List<String> _departments = [
    'الكل',
    'قسم الطوارئ',
    'وحدة العناية المركزة',
    'العمليات',
    'الأشعة',
    'المختبر',
    'العيادات الخارجية',
    'أخرى'
  ];

  final List<String> _statuses = [
    'الكل',
    'يعمل',
    'خارج الخدمة',
    'يحتاج صيانة',
    'قيد الصيانة'
  ];

  late Stream<QuerySnapshot> _devicesStream;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _devicesStream = FirebaseFirestore.instance
        .collection('devices')
        .where('hospital_id', isEqualTo: uid)
        .snapshots();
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
    return 'https://images.unsplash.com/photo-1581093458791-9f3c3900df4b?q=80&w=600&auto=format&fit=crop'; 
  }

  Future<void> _deleteDevice(BuildContext context, String docId, String deviceName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الجهاز', textAlign: TextAlign.right),
        content: Text('هل أنت متأكد من حذف "$deviceName"\nلا يمكن التراجع عن هذا الإجراء.', textAlign: TextAlign.right),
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
      await FirebaseFirestore.instance.collection('devices').doc(docId).delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حذف "$deviceName" بنجاح'), backgroundColor: Colors.red[700]));
      }
    }
  }

  void _showDeviceOptions(BuildContext context, String docId, String deviceName, Map<String, dynamic> data) {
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
              leading: const Icon(Icons.edit_rounded, color: Color(0xFF1E3A8A)),
              title: const Text('تعديل بيانات الجهاز', textAlign: TextAlign.right),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(
                  builder: (context) => EditDeviceScreen(deviceId: docId, deviceData: data),
                ));
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_rounded, color: Colors.red),
              title: const Text('حذف الجهاز', style: TextStyle(color: Colors.red), textAlign: TextAlign.right),
              onTap: () {
                Navigator.pop(ctx);
                _deleteDevice(context, docId, deviceName);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  String _statusEn(String status) {
    switch (status) {
      case 'working': return 'يعمل';
      case 'faulty': return 'خارج الخدمة';
      case 'maintenance': return 'قيد الصيانة';
      case 'يعمل': return 'يعمل';
      case 'يحتاج صيانة': return 'يحتاج صيانة';
      case 'خارج الخدمة': return 'خارج الخدمة';
      case 'قيد الصيانة': return 'قيد الصيانة';
      default: return status;
    }
  }

  Color _statusColor(String status) {
    status = _statusEn(status);
    switch (status) {
      case 'يعمل': return const Color(0xFF2EBA8A); 
      case 'يحتاج صيانة': return Colors.orange;
      case 'خارج الخدمة': return Colors.red;
      case 'قيد الصيانة': return Colors.amber;
      default: return Colors.grey;
    }
  }

  String _statusLabel(String status) {
    status = _statusEn(status);
    switch (status) {
      case 'يعمل': return 'In Service';
      case 'يحتاج صيانة': return 'Needs Maint.';
      case 'خارج الخدمة': return 'Faulty';
      case 'قيد الصيانة': return 'In Maintenance';
      default: return status;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Column(
        children: [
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
                      hintText: "ابحث باسم أو رقم الجهاز...",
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
                          value: _selectedDepartment,
                          hint: const Text('القسم', style: TextStyle(fontSize: 13)),
                          items: _departments.map((dep) => DropdownMenuItem(value: dep, child: Text(dep, style: const TextStyle(fontSize: 13)))).toList(),
                          onChanged: (val) => setState(() => _selectedDepartment = val),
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
                    ],
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _devicesStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("لا توجد أجهزة", style: TextStyle(fontWeight: FontWeight.bold)));
                }

                var docs = snapshot.data!.docs.toList();

                docs = docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final serial = (data['serial_number'] ?? '').toString().toLowerCase();
                  final department = data['department'] ?? '';
                  final status = _statusEn(data['status'] ?? 'يعمل');

                  if (_searchQuery.isNotEmpty && !name.contains(_searchQuery) && !serial.contains(_searchQuery)) {
                    return false;
                  }
                  
                  if (_selectedDepartment != null && _selectedDepartment != 'الكل' && department != _selectedDepartment) {
                    return false;
                  }

                  if (_selectedStatus != null && _selectedStatus != 'الكل' && status != _selectedStatus) {
                    return false;
                  }

                  return true;
                }).toList();

                if (docs.isEmpty) {
                  return const Center(child: Text("لم يتم العثور على أجهزة مطابقة للبحث"));
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(top: 15, bottom: 90, left: 15, right: 15),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    
                    final deviceName = data['name'] ?? 'جهاز غير معروف';
                    final deptRaw = data['department'] ?? 'أخرى';
                    final deptTag = deptRaw == 'المختبر' ? 'Lab' : deptRaw;
                    final serial = data['serial_number'] ?? 'غير محدد';
                    final status = data['status'] ?? 'working';

                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => DeviceDetailsScreen(
                          deviceId: doc.id,
                          deviceName: deviceName,
                        )),
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: _statusColor(status).withOpacity(0.4),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            )
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: data['image_base64'] != null
                                    ? Image.memory(
                                        base64Decode(data['image_base64']),
                                        fit: BoxFit.cover,
                                      )
                                    : Image.network(
                                        data['image_url'] ?? _getPlaceholderImage(deviceName, deptRaw),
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
                                        _statusColor(status).withOpacity(0.4),
                                        _statusColor(status).withOpacity(0.85),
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
                                          child: Text(deptTag, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
                                        ),
                                        GestureDetector(
                                          onTap: () => _showDeviceOptions(context, doc.id, deviceName, data),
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
                                                  color: _statusColor(status),
                                                  borderRadius: BorderRadius.circular(8),
                                                  boxShadow: [
                                                    BoxShadow(color: _statusColor(status).withOpacity(0.5), blurRadius: 8, offset: const Offset(0, 4)),
                                                  ],
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      status == 'working' ? Icons.check_circle_outline : (status == 'faulty' ? Icons.warning_amber_rounded : Icons.build_circle_outlined),
                                                      color: Colors.white,
                                                      size: 16,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(_statusLabel(status), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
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
                                                const Icon(Icons.qr_code_2_rounded, color: Colors.white70, size: 18),
                                                const SizedBox(width: 8),
                                                const Text("رقم الأصل:", style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    serial,
                                                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                                                    textDirection: TextDirection.ltr,
                                                    textAlign: TextAlign.right,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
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
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.extended(
                heroTag: "btn_ai",
                onPressed: () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) => const AiAssistantScreen()));
                },
                backgroundColor: Colors.purple,
                icon: const Icon(Icons.auto_awesome, color: Colors.white),
                label: const Text("Ask AI", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 15),
              FloatingActionButton(
                heroTag: "btn_add",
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
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const AddDeviceScreen()));
                  }
                },
                backgroundColor: const Color(0xFF1E3A8A),
                child: const Icon(Icons.add, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}