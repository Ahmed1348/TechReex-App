import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'add_user_screen.dart';

class HospitalUsersScreen extends StatelessWidget {
  const HospitalUsersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final curUser = FirebaseAuth.instance.currentUser;
    if (curUser == null) return const Scaffold(body: Center(child: Text("غير مسجل دخول")));

    return Scaffold(
      appBar: AppBar(
        title: const Text("المستخدمين"),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .where('parent_hospital_id', isEqualTo: curUser.uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Center(child: Text("لا يوجد مستخدمين فرعيين مضافين", style: TextStyle(fontSize: 16, color: Colors.grey)));
            }

            final users = snapshot.data!.docs;

            return ListView.builder(
              padding: const EdgeInsets.all(15),
              itemCount: users.length,
              itemBuilder: (context, index) {
                final userData = users[index].data() as Map<String, dynamic>;
                final name = userData['full_name'] ?? userData['email'] ?? 'مستخدم غير معروف';
                final role = userData['role'] ?? '';
                final dept = userData['department'] ?? '';

                String displayRole = role;
                if (role == 'device_user') displayRole = 'مستخدم جهاز ${dept.isNotEmpty ? '($dept)' : ''}';
                if (role == 'internal_engineer') displayRole = 'مهندس داخلي';

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF1E3A8A).withOpacity(0.1),
                      child: Icon(role == 'internal_engineer' ? Icons.engineering : Icons.person, color: const Color(0xFF1E3A8A)),
                    ),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(displayRole),
                    trailing: const Icon(Icons.arrow_back_ios_new, size: 14),
                  ),
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const AddUserScreen()));
        },
        backgroundColor: const Color(0xFF1E3A8A),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
