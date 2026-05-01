const functions = require("firebase-functions");
const admin = require("firebase-admin");
admin.initializeApp();

exports.onNotificationCreated = functions.firestore
  .document("notifications/{docId}")
  .onCreate(async (snap, context) => {
    const notificationData = snap.data();
    
    const targetUserId = notificationData.targetUserId;
    const title = notificationData.title || "إشعار جديد";
    const body = notificationData.body || "";
    
    if (!targetUserId) {
      console.log("No targetUserId provided in notification doc");
      return null;
    }

    try {
      // جلب توكن FCM الخاص بالمستخدم من مجموعة users
      const userDoc = await admin.firestore().collection("users").doc(targetUserId).get();
      if (!userDoc.exists) {
        console.log(`User ${targetUserId} not found`);
        return null;
      }

      const userData = userDoc.data();
      const fcmToken = userData.fcmToken;

      if (!fcmToken) {
        console.log(`User ${targetUserId} does not have an fcmToken`);
        return null;
      }

      // إعداد البيانات المرسلة للأندرويد و iOS
      const payload = {
        notification: {
          title: title,
          body: body,
        },
        android: {
          priority: "high",
          notification: {
            sound: "default",
            channelId: "teechrex_high_importance_channel" // نفس اسم القناة في Flutter
          }
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              contentAvailable: true
            }
          }
        },
        token: fcmToken,
      };

      // إرسال الإشعار
      const response = await admin.messaging().send(payload);
      console.log("Successfully sent FCM message:", response);
      return response;

    } catch (error) {
      console.error("Error sending push notification:", error);
      return null;
    }
});
