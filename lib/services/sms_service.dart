import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class SmsService {
  static const String _accountSid = 'AC5b446421f5be0b5aab98b8501b28bcee';
  static const String _authToken = '99205d631c530a87f40c9b90dd1c6f0f';
  static const String _twilioNumber = '+19475291318';

  /// دالة لمعالجة وتنسيق رقم الجوال للترميز الدولي (اليمن والسعودية)
  static String _formatPhoneNumber(String phone) {
    phone = phone.replaceAll(RegExp(r'[\s\-]'), '');
    
    // دعم أرقام اليمن (تبدأ بـ 7 وطولها 9 أرقام مثل 781623751)
    if (phone.startsWith('7') && phone.length == 9) {
      return '+967$phone';
    } else if (phone.startsWith('00967')) {
      return '+967${phone.substring(5)}';
    }
    // دعم أرقام السعودية
    else if (phone.startsWith('05')) {
      return '+966${phone.substring(1)}';
    } else if (phone.startsWith('5') && phone.length == 9) {
      return '+966$phone';
    } 
    // إذا كان لا يبدأ بـ + نضعها له
    else if (!phone.startsWith('+')) {
      return '+$phone';
    }
    return phone;
  }

  /// إرسال رسالة نصية قصيرة SMS عبر واجهة Twilio
  static Future<bool> sendSms({
    required String targetPhone,
    required String message,
  }) async {
    try {
      final formattedPhone = _formatPhoneNumber(targetPhone);
      final url = Uri.parse('https://api.twilio.com/2010-04-01/Accounts/$_accountSid/Messages.json');
      
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Basic ${base64Encode(utf8.encode('$_accountSid:$_authToken'))}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'From': _twilioNumber,
          'To': formattedPhone,
          'Body': message,
        },
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        debugPrint('✅ SMS Sent Successfully to $formattedPhone');
        return true;
      } else {
        debugPrint('❌ Failed to send SMS: ${response.statusCode}');
        debugPrint('Response: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('❌ Exception while sending SMS: $e');
      return false;
    }
  }
}
