import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import '../request_details_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';

class RequestsTab extends StatefulWidget {
  const RequestsTab({super.key});

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}
class _RequestsTabState extends State<RequestsTab> {
  // Search & filter
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedPriority;

  final List<String> _priorities = ['الكل', 'عالية', 'متوسطة', 'منخفضة'];

  late Stream<DocumentSnapshot> _userStream;
  Stream<QuerySnapshot>? _requestsStream;
  String? _currentSpecialization;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _userStream = FirebaseFirestore.instance.collection('users').doc(uid).snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<DocumentSnapshot>(
      stream: _userStream,
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final userData = userSnapshot.data?.data() as Map<String, dynamic>?;
        final status = userData?['status'] ?? '';
        final List<dynamic> rawCategories = userData?['device_categories'] ?? [];
        final List<String> deviceCategories = rawCategories.map((e) => e.toString()).toList();
        
        final List<dynamic> rawServices = userData?['services'] ?? [];
        final List<String> services = rawServices.map((e) => e.toString()).toList();

        if (deviceCategories.isEmpty) {
          return Center(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.engineering, size: 80, color: Colors.grey[300]),
              const SizedBox(height: 15),
              Text('لا يمكن عرض الطلبات', style: TextStyle(fontSize: 18, color: Colors.grey[600], fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('يرجى تحديث مجالات العمل والخدمات لتلقي الطلبات المناسبة', style: TextStyle(fontSize: 13, color: Colors.grey[400])),
            ]),
          );
        }

        String categoriesHash = deviceCategories.join(',');
        if (_currentSpecialization != categoriesHash) {
          _currentSpecialization = categoriesHash;
          _requestsStream = FirebaseFirestore.instance
              .collection('maintenance_requests')
              .where('status', isEqualTo: 'open')
              .where('device_category', whereIn: deviceCategories.take(10).toList())
              .snapshots();
        }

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
                  value: _selectedPriority,
                  hint: const Text('تصفية حسب الأولوية', style: TextStyle(fontSize: 13)),
                  items: _priorities.map((p) => DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: (val) => setState(() => _selectedPriority = val),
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

        // قائمة الطلبات
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _requestsStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('خطأ: ${snapshot.error}'));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              var docs = snapshot.data?.docs ?? [];

              if (docs.isEmpty) {
                return Center(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.inbox_rounded, size: 80, color: Colors.grey[300]),
                    const SizedBox(height: 15),
                    Text('لا توجد طلبات متاحة حالياً لتخصصك', style: TextStyle(fontSize: 18, color: Colors.grey[600], fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('ستظهر طلبات الصيانة لتخصصاتك هنا تلقائياً', style: TextStyle(fontSize: 13, color: Colors.grey[400])),
                  ]),
                );
              }

              // Apply local filters
              docs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final hospital = (data['hospital_name'] ?? '').toString().toLowerCase();
                final device = (data['device_name'] ?? '').toString().toLowerCase();
                final priority = data['priority'] ?? '';
                final serviceType = data['service_type'] ?? 'صيانة وإصلاح';

                // التحقق من توافق نوع الخدمة مع مهارات المهندس
                if (!services.contains(serviceType)) {
                  // إذا كانت الخدمة المطلوبة غير موجودة في خدمات المهندس المختارة، نقوم بإخفاء الطلب
                  // ملاحظة: قمنا بتضمين 'صيانة وإصلاح' كخدمة قياسية أيضاً
                  return false;
                }

                if (_searchQuery.isNotEmpty && !hospital.contains(_searchQuery) && !device.contains(_searchQuery)) return false;
                if (_selectedPriority != null && _selectedPriority != 'الكل' && priority != _selectedPriority) return false;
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

                  final priority = data['priority'];
                  final serviceType = data['service_type'] ?? 'صيانة وإصلاح';
                  
                  Color priorityColor = Colors.green;
                  if (priority == 'عالية') priorityColor = Colors.red;
                  if (priority == 'متوسطة') priorityColor = Colors.orange;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      color: Colors.white,
                      border: Border.all(color: Colors.black.withOpacity(0.03)),
                      boxShadow: [
                        BoxShadow(color: const Color(0x0A000000), blurRadius: 30, offset: const Offset(0, 10))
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
                                : (data['fault_image_url'] != null || data['device_image_url'] != null
                                    ? CachedNetworkImage(
                                        imageUrl: data['fault_image_url'] ?? data['device_image_url'],
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) => Container(color: const Color(0xFF1E3A8A)),
                                        errorWidget: (context, url, error) => const Icon(Icons.error),
                                      )
                                    : Container(color: const Color(0xFF1E3A8A))),
                          ),
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    priorityColor.withOpacity(0.4),
                                    priorityColor.withOpacity(0.85),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (priority != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.flag, size: 14, color: priorityColor),
                                            const SizedBox(width: 4),
                                            Text(
                                              "أولوية $priority", 
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: priorityColor)
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      const SizedBox.shrink(),
                                    Row(
                                      children: [
                                        Text(data['hospital_name'] ?? 'مستشفى', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                                        if (data['hospital_logo_url'] != null) ...[
                                          const SizedBox(width: 8),
                                          Hero(
                                            tag: 'hospital_logo_${doc.id}',
                                            child: CircleAvatar(
                                              radius: 14,
                                              backgroundImage: CachedNetworkImageProvider(data['hospital_logo_url']),
                                              backgroundColor: Colors.transparent,
                                            ),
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
                                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, height: 1.2),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          if ((data['device_category'] ?? '').toString().isNotEmpty && data['device_category'] != 'أخرى')
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: priorityColor.withOpacity(0.9),
                                                borderRadius: BorderRadius.circular(8),
                                                boxShadow: [BoxShadow(color: priorityColor.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))],
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.category_rounded, color: Colors.white, size: 16),
                                                  const SizedBox(width: 6),
                                                  Text(data['device_category'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                                ],
                                              ),
                                            ),
                                          if (serviceType != 'صيانة وإصلاح' && serviceType != 'صيانة وإصلاح أعطال') ...[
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
                                      if ((data['fault_type'] ?? '').toString().isNotEmpty && data['fault_type'] != 'لا يوجد') ...[
                                        const SizedBox(height: 8),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.4),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: Colors.white.withOpacity(0.1)),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(serviceType == 'توفير قطع الغيار' ? Icons.extension_rounded : Icons.warning_rounded, color: Colors.orange[400], size: 16),
                                              const SizedBox(width: 6),
                                              Text(serviceType == 'توفير قطع الغيار' ? "القطعة:" : "العطل:", style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  data['fault_type'],
                                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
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
                                
                                const Divider(height: 16, color: Colors.white24),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      if (status != 'active') {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("عذراً، يجب تفعيل حسابك من الإدارة لتتمكن من تقديم العروض", textAlign: TextAlign.right),
                                            backgroundColor: Colors.orange,
                                          )
                                        );
                                        return;
                                      }
                                      Navigator.push(context, MaterialPageRoute(
                                        builder: (context) => RequestDetailsScreen(requestId: doc.id, requestData: data),
                                      ));
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: priorityColor,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      elevation: 0,
                                    ),
                                    child: const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.search, size: 18),
                                        SizedBox(width: 6),
                                        Text('معاينة وتقديم عرض', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ),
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