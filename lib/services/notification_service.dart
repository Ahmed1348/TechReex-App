import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;
import 'fcm_helper.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint("📩 Background Message: ${message.messageId}");
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> init() async {
    try {
      if (kIsWeb) {
        // الويب لا يدعم إشعارات FCM بدون إعداد Service Worker
        // نكتفي بنظام الإشعارات المباشر من Firestore للويب
        _listenToFirestoreNotifications();
        return;
      }

      // 1. طلب الصلاحيات للأجهزة المحمولة
      NotificationSettings settings = await _fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        // 2. تهيئة Local Notifications
        const AndroidInitializationSettings initializationSettingsAndroid =
            AndroidInitializationSettings('@mipmap/ic_launcher');
        
        const InitializationSettings initializationSettings = InitializationSettings(
          android: initializationSettingsAndroid,
        );

        await _localNotifications.initialize(initializationSettings);

        // 3. الاستماع لرسائل Firebase FCM
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          _showLocalNotification(message.notification?.title ?? 'إشعار جديد', message.notification?.body ?? '');
        });

        // 4. حفظ Token وتحديثه
        await saveDeviceToken();
        _fcm.onTokenRefresh.listen((newToken) async {
          await _updateTokenInFirestore(newToken);
        });

        // 5. الاستماع لـ Firestore أيضاً في حال فقدان الـ Push
        _listenToFirestoreNotifications();

        // 6. تفعيل معالج الخلفية (Background Handler)
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
      }
    } catch (e) {
      debugPrint('Error initializing notifications: $e');
    }
  }

  void _listenToFirestoreNotifications() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user != null) {
        _firestore
          .collection('notifications')
          .where('targetUserId', isEqualTo: user.uid)
          .where('isRead', isEqualTo: false)
          .snapshots()
          .listen((snapshot) {
            for (var change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.added) {
                final data = change.doc.data() as Map<String, dynamic>?;
                if (data != null) {
                  _showLocalNotification(data['title'] ?? 'إشعار جديد', data['body'] ?? '');
                  change.doc.reference.update({'isRead': true});
                }
              }
            }
        });
      }
    });
  }

  Future<void> saveDeviceToken() async {
    if (kIsWeb) return; // Web requires VAPID key which needs extra setup
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      String? token = await _fcm.getToken();
      if (token != null) {
        await _updateTokenInFirestore(token);
      }
    }
  }

  Future<void> _updateTokenInFirestore(String token) async {
    User? user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await _firestore.collection('users').doc(user.uid).set({
        'fcmToken': token,
      }, SetOptions(merge: true));
    }
  }

  Future<void> _showLocalNotification(String title, String body) async {
    if (kIsWeb) {
      debugPrint('🔔 Web Notification: $title - $body');
      return; 
    }

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'teechrex_high_importance_channel',
      'Teechrex Notifications',
      channelDescription: 'This channel is used for important notifications.',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
    );
    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);
    
    await _localNotifications.show(
      DateTime.now().millisecond,
      title,
      body,
      platformChannelSpecifics,
    );
  }

  // إرسال إشعار داخلي في Firestore ومحاولة تفعيل FCM عبر وظيفة خارجية لو أمكن
  static Future<void> sendNotification({
    required String targetUserId,
    required String title,
    required String body,
    String? requestId,
  }) async {
    // 1. الحفظ في فايرستور للتنبيهات داخل التطبيق
    await FirebaseFirestore.instance.collection('notifications').add({
      'targetUserId': targetUserId,
      'title': title,
      'body': body,
      'requestId': requestId,
      'isRead': false,
      'created_at': FieldValue.serverTimestamp(),
    });

    // 2. إرسال FCM مباشر عبر HTTP v1 API
    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(targetUserId).get();
      final fcmToken = userDoc.data()?['fcmToken'];
      if (fcmToken != null) {
        await _sendDirectPushNotification(targetToken: fcmToken, title: title, body: body);
      }
    } catch (e) {
      debugPrint("Error sending direct FCM: $e");
    }
  }

  static Future<void> _sendDirectPushNotification({
    required String targetToken,
    required String title,
    required String body,
  }) async {
    final String? serverToken = await getFCMToken();
    if (serverToken == null) return;

    const String projectId = "teechrex-med-app-9923";
    const String endpoint = "https://fcm.googleapis.com/v1/projects/$projectId/messages:send";

    final Map<String, dynamic> message = {
      'message': {
        'token': targetToken,
        'notification': {
          'title': title,
          'body': body,
        },
        'android': {
          'notification': {
            'sound': 'default',
            'channel_id': 'teechrex_high_importance_channel',
          }
        },
        'apns': {
          'payload': {
            'aps': {
              'sound': 'default',
              'content-available': 1,
            }
          }
        }
      }
    };

    final response = await http.post(
      Uri.parse(endpoint),
      headers: <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $serverToken',
      },
      body: jsonEncode(message),
    );
    
    if (response.statusCode == 200) {
      debugPrint("Direct FCM sent successfully");
    } else {
      debugPrint("Direct FCM failed: ${response.body}");
    }
  }

  // إرسال إشعار لمجموعة مستخدمين (مثل جميع المهندسين)
  static Future<void> sendNotificationToEngineers({
    required String title,
    required String body,
    String? requestId,
  }) async {
    final engineersSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'engineer')
        .where('status', whereIn: ['approved', 'active'])
        .get();

    for (var doc in engineersSnapshot.docs) {
      await sendNotification(
        targetUserId: doc.id,
        title: title,
        body: body,
        requestId: requestId,
      );
    }
  }

  // إرسال إشعار لمركز إشعارات الإدارة العامة والموظفين
  static Future<void> sendAdminNotification({
    required String title,
    required String body,
    required String type, // 'new_user', 'new_request', 'offer_accepted', 'dispute'
    String? referenceId,
  }) async {
    try {
      await FirebaseFirestore.instance.collection('admin_notifications').add({
        'title': title,
        'body': body,
        'type': type,
        'referenceId': referenceId,
        'created_at': FieldValue.serverTimestamp(),
        'readBy': [], // قائمة بأسماء أو معرفات المدراء الذين قرأوا الإشعار
      });
    } catch (e) {
      debugPrint("Error sending admin notification: $e");
    }
  }
}
