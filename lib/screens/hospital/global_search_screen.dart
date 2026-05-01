import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'device_details_screen.dart'; 
import 'request_routing_dialog.dart'; 
import 'request_offers_screen.dart'; 
import '../chat/chat_screen.dart';

class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  List<DocumentSnapshot> _allDevices = [];
  List<DocumentSnapshot> _allRequests = [];
  bool _isLoadingData = true;

  @override
  void initState() {
    super.initState();
    _loadAllHospitalData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // نحمل البيانات لمرة واحدة لتسريع عملية البحث وتوفير قراءات قاعدة البيانات
  Future<void> _loadAllHospitalData() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    try {
      final devicesSnap = await FirebaseFirestore.instance.collection('devices').where('hospital_id', isEqualTo: uid).get();
      final requestsSnap = await FirebaseFirestore.instance.collection('maintenance_requests').where('hospital_id', isEqualTo: uid).get();
      
      setState(() {
        _allDevices = devicesSnap.docs;
        _allRequests = requestsSnap.docs;
        _isLoadingData = false;
      });
    } catch (e) {
      debugPrint("Error loading search data: $e");
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  void _openRequest(BuildContext context, Map<String, dynamic> data, String docId) {
    final rType = data['request_type'] ?? 'Public_Market';
    if (rType == 'Pending_Admin') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => RequestRoutingDialog(requestId: docId, requestData: data),
      );
      return;
    }
    if (data['chat_id'] != null) {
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
              otherPartyName: data['assigned_engineer_name'] ?? 'المهندس',
              deviceName: data['device_name'] ?? '',
            ),
          ),
        ),
      );
    } else if (rType == 'Public_Market') {
      Navigator.push(context, MaterialPageRoute(
        builder: (context) => RequestOffersScreen(requestId: docId, deviceName: data['device_name'] ?? ''),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Container(
          height: 40,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(fontSize: 15),
              onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
              decoration: InputDecoration(
                hintText: "ابحث عن الأجهزة أو الطلبات...",
                hintStyle: TextStyle(color: Colors.grey[400]),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
                suffixIcon: _searchQuery.isNotEmpty 
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator())
          : _searchQuery.trim().isEmpty 
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_rounded, size: 80, color: Colors.grey[300]),
                      const SizedBox(height: 15),
                      Text("ابحث في كامل نظامك بكلمة واحدة", style: TextStyle(color: Colors.grey[500], fontSize: 16)),
                    ],
                  ),
                )
              : Builder(
                  builder: (context) {
                    final query = _searchQuery.trim();
                    
                    final matchedDevices = _allDevices.where((d) {
                      final data = d.data() as Map<String, dynamic>;
                      final name = (data['name'] ?? '').toString().toLowerCase();
                      final serial = (data['serial_number'] ?? '').toString().toLowerCase();
                      return name.contains(query) || serial.contains(query);
                    }).toList();

                    final matchedRequests = _allRequests.where((d) {
                      final data = d.data() as Map<String, dynamic>;
                      final devName = (data['device_name'] ?? '').toString().toLowerCase();
                      final fault = (data['fault_type'] ?? '').toString().toLowerCase();
                      return devName.contains(query) || fault.contains(query);
                    }).toList();

                    if (matchedDevices.isEmpty && matchedRequests.isEmpty) {
                      return Center(
                        child: Text("لم يتم العثور على نتائج بكلمة '$_searchQuery'", style: TextStyle(color: Colors.grey[600], fontSize: 15)),
                      );
                    }

                    final List<Map<String, dynamic>> combinedResults = [];
                    for (var doc in matchedDevices) {
                      combinedResults.add({'type': 'device', 'docId': doc.id, 'data': doc.data()});
                    }
                    for (var doc in matchedRequests) {
                      combinedResults.add({'type': 'request', 'docId': doc.id, 'data': doc.data()});
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(15),
                      itemCount: combinedResults.length,
                      itemBuilder: (context, index) {
                        final item = combinedResults[index];
                        final isDevice = item['type'] == 'device';
                        final data = item['data'] as Map<String, dynamic>;
                        
                        final title = isDevice ? (data['name'] ?? '') : (data['device_name'] ?? '');
                        final subtitle = isDevice ? 'رقم التسلسل: ${data['serial_number'] ?? ''}' : 'العطل: ${data['fault_type'] ?? ''}';
                        final tag = isDevice ? 'جهاز طبي' : 'طلب صيانة';
                        final icon = isDevice ? Icons.biotech : Icons.build_circle;
                        final iconColor = isDevice ? const Color(0xFF1E3A8A) : Colors.orange[700]!;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          elevation: 1,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () {
                              if (isDevice) {
                                Navigator.push(context, MaterialPageRoute(
                                  builder: (context) => DeviceDetailsScreen(deviceId: item['docId'], deviceName: title),
                                ));
                              } else {
                                _openRequest(context, data, item['docId']);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Directionality(
                                textDirection: TextDirection.rtl,
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
                                      child: Icon(icon, color: iconColor, size: 24),
                                    ),
                                    const SizedBox(width: 15),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), overflow: TextOverflow.ellipsis)),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(8)),
                                                child: Text(tag, style: TextStyle(color: Colors.grey[700], fontSize: 11, fontWeight: FontWeight.bold)),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 5),
                                          Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
