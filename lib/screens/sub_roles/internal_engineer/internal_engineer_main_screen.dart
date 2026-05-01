import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../auth/login_screen.dart';
import 'internal_requests_list.dart';

class InternalEngineerMainScreen extends StatefulWidget {
  const InternalEngineerMainScreen({super.key});

  @override
  State<InternalEngineerMainScreen> createState() => _InternalEngineerMainScreenState();
}

class _InternalEngineerMainScreenState extends State<InternalEngineerMainScreen> {

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("TechReex - المهندس الداخلي", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false, 
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _logout(),
          ),
        ],
      ),
      body: const InternalRequestsList(),
    );
  }
}
