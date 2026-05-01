import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'login_screen.dart';
import '../admin/admin_main_screen.dart';
import '../engineer/engineer_main_screen.dart';
import '../hospital/hospital_main_screen.dart';
import '../sub_roles/device_user/device_user_main_screen.dart';
import '../sub_roles/internal_engineer/internal_engineer_main_screen.dart';
import 'pending_approval_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // If the stream is loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Color(0xFF5D8BF4))),
          );
        }

        // If not authenticated, go to LoginScreen
        if (!snapshot.hasData) {
          return const LoginScreen();
        }

        // User is authenticated, need to fetch their role from Firestore
        final user = snapshot.data!;
        
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator(color: Color(0xFF5D8BF4))),
              );
            }

            if (userSnapshot.hasError || !userSnapshot.hasData || !userSnapshot.data!.exists) {
              return const _SignOutAndRedirect(message: "بيانات الحساب غير موجودة، يرجى تسجيل الدخول مجدداً");
            }

            final data = userSnapshot.data!.data() as Map<String, dynamic>?;
            final role = data?['role'] ?? '';
            final status = data?['status'] ?? 'pending';

            if (role == 'engineer') {
              // Engineers can browse the app with 'incomplete' and 'pending' status
              if (status == 'suspended') {
                return const _SignOutAndRedirect(message: "تم تعليق حسابك من قبل الإدارة.");
              }
              return const EngineerMainScreen();
            } else if (role == 'hospital' || role == 'hospital_manager') {
              if (status == 'suspended') {
                return const _SignOutAndRedirect(message: "تم تعليق حسابك. تواصل مع الإدارة للمزيد من المعلومات.");
              }
              // Allow 'incomplete', 'pending', and 'active' to enter the app
              return const HospitalMainScreen();
            } else if (role == 'device_user') {
              return const DeviceUserMainScreen();
            } else if (role == 'internal_engineer') {
              return const InternalEngineerMainScreen();
            } else if (role == 'admin' || role == 'employee') {
              return const AdminMainScreen();
            }

            return const _SignOutAndRedirect(message: "حساب غير مسجل أو دور غير محدد");
          },
        );
      },
    );
  }
}

class _SignOutAndRedirect extends StatefulWidget {
  final String message;
  const _SignOutAndRedirect({required this.message});

  @override
  State<_SignOutAndRedirect> createState() => _SignOutAndRedirectState();
}

class _SignOutAndRedirectState extends State<_SignOutAndRedirect> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(widget.message, textAlign: TextAlign.right),
          backgroundColor: Colors.orange,
        ));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: Color(0xFF5D8BF4))),
    );
  }
}
