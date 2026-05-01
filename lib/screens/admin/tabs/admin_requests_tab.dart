import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../admin_request_details_screen.dart';

class AdminRequestsTab extends StatefulWidget {
  const AdminRequestsTab({super.key});

  @override
  State<AdminRequestsTab> createState() => _AdminRequestsTabState();
}

class _AdminRequestsTabState extends State<AdminRequestsTab> {
  String _filter = 'all';
  late Future<QuerySnapshot> _requestsFuture;

  @override
  void initState() {
    super.initState();
    _requestsFuture = FirebaseFirestore.instance.collection('maintenance_requests').get();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'open': return Colors.blue;
      case 'in_progress': return Colors.orange;
      case 'awaiting_parts': return Colors.purple;
      case 'completed': return Colors.green;
      case 'unrepairable': return Colors.red;
      default: return Colors.grey;
    }
  }

  String _statusText(String status) {
    switch (status) {
      case 'open': return 'مفتوح';
      case 'in_progress': return 'قيد الإصلاح';
      case 'awaiting_parts': return 'بانتظار قطع غيار';
      case 'completed': return 'مكتمل';
      case 'unrepairable': return 'غير قابل للإصلاح';
      default: return status;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'open': return Icons.inbox_rounded;
      case 'in_progress': return Icons.build_rounded;
      case 'awaiting_parts': return Icons.hourglass_top_rounded;
      case 'completed': return Icons.check_circle_rounded;
      case 'unrepairable': return Icons.cancel_rounded;
      default: return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {

    return Column(
      children: [
        // Filter
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          color: Colors.grey[50],
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              children: [
                _chip("الكل", 'all'),
                _chip("مفتوح", 'open'),
                _chip("قيد التنفيذ", 'in_progress'),
                _chip("انتظار قطع", 'awaiting_parts'),
                _chip("مكتمل", 'completed'),
                _chip("غير قابل", 'unrepairable'),
              ].map((w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: w)).toList(),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<QuerySnapshot>(
            future: _requestsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(child: Text("لا توجد طلبات", style: TextStyle(color: Colors.grey[600])));
              }

              final allDocs = snapshot.data!.docs;
              final filteredDocs = allDocs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                if (_filter == 'all') return true;
                return data['status'] == _filter;
              }).toList();

              if (filteredDocs.isEmpty) {
                return Center(child: Text("لا توجد طلبات بهذه الحالة", style: TextStyle(color: Colors.grey[600])));
              }

              // Sort locally by created_at
              final sorted = filteredDocs..sort((a, b) {
                final d1 = (a.data() as Map)['created_at'] as Timestamp?;
                final d2 = (b.data() as Map)['created_at'] as Timestamp?;
                if (d1 == null && d2 == null) return 0;
                if (d1 == null) return 1;
                if (d2 == null) return -1;
                return d2.compareTo(d1);
              });

              return ListView.builder(
                padding: const EdgeInsets.all(15),
                itemCount: sorted.length,
                itemBuilder: (context, index) {
                  final data = sorted[index].data() as Map<String, dynamic>;
                  final status = data['status'] ?? 'open';
                  final color = _statusColor(status);

                  return GestureDetector(
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(
                        builder: (_) => AdminRequestDetailsScreen(requestId: sorted[index].id, requestData: data),
                      ));
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
                        border: Border(right: BorderSide(color: color, width: 4)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(_statusIcon(status), color: color, size: 13),
                                      const SizedBox(width: 4),
                                      Text(_statusText(status), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ),
                                Text(data['hospital_name'] ?? 'مستشفى', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E3A8A))),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text("الجهاز: ${data['device_name'] ?? '-'}", textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(data['description'] ?? '', textAlign: TextAlign.right, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                            if (data['assigned_engineer_name'] != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(data['assigned_engineer_name'], style: const TextStyle(color: Color(0xFF5D8BF4), fontWeight: FontWeight.w600, fontSize: 13)),
                                  const SizedBox(width: 5),
                                  const Text("المهندس المسند:", style: TextStyle(color: Colors.grey, fontSize: 12)),
                                  const SizedBox(width: 5),
                                  const Icon(Icons.engineering, size: 16, color: Color(0xFF5D8BF4)),
                                ],
                              ),
                            ],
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
    );
  }

  Widget _chip(String label, String value) {
    final selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1E3A8A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? const Color(0xFF1E3A8A) : Colors.grey[300]!),
        ),
        child: Text(label, style: TextStyle(color: selected ? Colors.white : Colors.grey[700], fontWeight: FontWeight.w600, fontSize: 12)),
      ),
    );
  }
}
