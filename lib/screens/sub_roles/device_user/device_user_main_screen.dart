import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../auth/login_screen.dart';
import 'device_user_devices_tab.dart';
import 'device_user_requests_tab.dart';

class DeviceUserMainScreen extends StatefulWidget {
  const DeviceUserMainScreen({super.key});

  @override
  State<DeviceUserMainScreen> createState() => _DeviceUserMainScreenState();
}

class _DeviceUserMainScreenState extends State<DeviceUserMainScreen> {
  int _selectedIndex = 1;

  final List<Widget> _pages = [
    const DeviceUserRequestsTab(),
    const DeviceUserDevicesTab(),
  ];

  String _getTitle() {
    switch (_selectedIndex) {
      case 0: return "طلبات الصيانة";
      case 1: return "أجهزة القسم";
      default: return "TechReex";
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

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
        title: Text(_getTitle(), style: const TextStyle(fontWeight: FontWeight.bold)),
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
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF1E3A8A),
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.build_circle_outlined), label: "طلباتي"),
          BottomNavigationBarItem(icon: Icon(Icons.biotech_outlined), label: "الأجهزة"),
        ],
      ),
    );
  }
}
