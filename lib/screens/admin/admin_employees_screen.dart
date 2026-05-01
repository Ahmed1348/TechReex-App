import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_employee_screen.dart';

class AdminEmployeesScreen extends StatelessWidget {
  const AdminEmployeesScreen({super.key});

  Future<void> _toggleEmployeeStatus(BuildContext context, String uid, String currentStatus) async {
    final newStatus = currentStatus == 'active' ? 'suspended' : 'active';
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({'status': newStatus});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(newStatus == 'active' ? "تم تفعيل حساب الموظف" : "تم إيقاف حساب الموظف", textAlign: TextAlign.right), backgroundColor: newStatus == 'active' ? Colors.green : Colors.orange),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e", textAlign: TextAlign.right), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text('إدارة الموظفين والصلاحيات', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEmployeeScreen()));
        },
        backgroundColor: const Color(0xFF5D8BF4),
        icon: const Icon(Icons.add_moderator_rounded, color: Colors.white),
        label: const Text("موظف جديد", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'employee').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: Color(0xFF1E3A8A)));
            }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 80, color: Colors.grey[400]),
                    const SizedBox(height: 15),
                    Text("لا يوجد موظفين حالياً", style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                    const SizedBox(height: 10),
                    const Text("اضغط على الزر أدناه لإضافة أول موظف", style: TextStyle(color: Colors.grey)),
                  ],
                ),
              );
            }

            final docs = snapshot.data!.docs;

            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index].data() as Map<String, dynamic>;
                final uid = docs[index].id;
                final name = data['full_name'] ?? 'بدون اسم';
                final email = data['email'] ?? '';
                final jobTitle = data['job_title'] ?? 'موظف إدارة';
                final dept = data['department'] ?? 'غير محدد';
                final status = data['status'] ?? 'active';
                final isActive = status == 'active';

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  margin: const EdgeInsets.only(bottom: 15),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: isActive ? const Color(0xFF1E3A8A).withOpacity(0.1) : Colors.red.withOpacity(0.1),
                              child: Icon(Icons.person_outline, color: isActive ? const Color(0xFF1E3A8A) : Colors.red, size: 30),
                            ),
                            const SizedBox(width: 15),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                                  Text(email, style: const TextStyle(color: Colors.grey, fontSize: 13)),
                                  const SizedBox(height: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(5)),
                                    child: Text("$dept - $jobTitle", style: const TextStyle(color: Colors.blue, fontSize: 12, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (val) {
                                if (val == 'toggle_status') {
                                  _toggleEmployeeStatus(context, uid, status);
                                }
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'toggle_status',
                                  child: Row(
                                    children: [
                                      Icon(isActive ? Icons.block : Icons.check_circle_outline, color: isActive ? Colors.red : Colors.green),
                                      const SizedBox(width: 10),
                                      Text(isActive ? "إيقاف الحساب" : "تفعيل الحساب"),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Divider(height: 25),
                        const Text("الصلاحيات الممنوحة:", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 8),
                        _buildPermissionsChips(data['permissions'] ?? {}),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildPermissionsChips(Map<String, dynamic> perms) {
    List<Widget> chips = [];
    
    if (perms['verify_engineers'] == true || perms['verify_hospitals'] == true) {
      chips.add(_chip("التوثيق والامتثال", Colors.orange));
    }
    if (perms['monitor_live_requests'] == true || perms['manage_active_tasks'] == true) {
      chips.add(_chip("إدارة العمليات", Colors.green));
    }
    if (perms['chat_support'] == true || perms['manage_disputes'] == true || perms['view_ratings'] == true) {
      chips.add(_chip("الجودة والدعم", Colors.purple));
    }

    if (chips.isEmpty) {
      return const Text("لا يوجد صلاحيات محددة", style: TextStyle(color: Colors.grey, fontSize: 12));
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: chips,
    );
  }

  Widget _chip(String label, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(label, style: TextStyle(color: color[700], fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}
