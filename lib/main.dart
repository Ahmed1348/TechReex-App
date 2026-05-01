import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'screens/auth/auth_gate.dart';
import 'services/notification_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'widgets/offline_banner.dart';

void main() async {
  // تأمين تهيئة إطارات العمل
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // تفعيل التخزين المحلي لفايربيس (Offline Mode)
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // تهيئة الإشعارات بشكل غير متزامن لكي تفتح الشاشة فوراً في وضع الأوفلاين
  NotificationService().init().catchError((e) {
    debugPrint('Error initializing notifications: $e');
  });

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false, // إخفاء علامة الـ Debug
      title: 'Med Service',
      
      // تغليف التطبيق بشريط تنبيه حالة الاتصال العالمي واتجاه النص
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl, // فرض الاتجاه من اليمين لليسار عالمياً
          child: OfflineBanner(child: child!),
        );
      },

      // إعدادات الثيم العالمي الفاخر (Premium UI/UX)
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC), // خلفية ثلجية حديثة
        primaryColor: const Color(0xFF2563EB), // أزرق ملكي ساطع
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          primary: const Color(0xFF2563EB),
          secondary: const Color(0xFF38BDF8),
          background: const Color(0xFFF8FAFC),
        ),
        // تعيين الخط الاحترافي Almarai
        textTheme: GoogleFonts.almaraiTextTheme().apply(
          bodyColor: const Color(0xFF0F172A),
          displayColor: const Color(0xFF0F172A),
        ),
        // تخصيص الأشرطة العلوية لتكون شفافة ومندمجة
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: Color(0xFF0F172A)),
        ),
        // تخصيص البطاقات بظلال ناعمة جداً
        cardTheme: CardTheme(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.black.withOpacity(0.03)),
          ),
          margin: EdgeInsets.zero,
        ),
        // تحسين الحقول لتكون نقية وحديثة
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.black.withOpacity(0.05)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.black.withOpacity(0.05)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5),
          ),
          labelStyle: TextStyle(color: Colors.grey[600], fontSize: 14),
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
        ),
        // تخصيص الأزرار بتصميم مسطح وحيوي
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            minimumSize: const Size(double.infinity, 56),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ),
      
      // نقطة الانطلاق
      home: const AuthGate(),
    );
  }
}