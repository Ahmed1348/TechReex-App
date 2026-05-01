import 'dart:convert';
import 'package:http/http.dart' as http;

class AiService {
  static const String _apiKey = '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';
  static const String _endpoint = 'https://api.groq.com/openai/v1/chat/completions';

  static Future<String> enhanceFaultDescription({
    required String hospitalName,
    required String deviceName,
    required String faultType,
    Map<String, dynamic>? deviceData,
    required String initialDescription,
  }) async {
    try {
      String deviceDetailsStr = '';
      if (deviceData != null) {
        deviceDetailsStr = '''
معلومات الجهاز الفنية:
- الموقع/القسم: ${deviceData['location'] ?? deviceData['department'] ?? 'غير محدد'}
- التصنيف: ${deviceData['category'] ?? 'غير محدد'}
- الشركة المصنعة: ${deviceData['manufacturer'] ?? 'غير محدد'}
- الموديل: ${deviceData['model'] ?? 'غير محدد'}
- الرقم التسلسلي: ${deviceData['serial_number'] ?? 'غير محدد'}
''';
      }

      final prompt = '''
أنت مهندس خبير ومساعد ذكي في الصيانة الطبية. 
بناءً على المعطيات التالية، قم بكتابة وصف عطل فني احترافي، مباشر، ومختصر جداً، موجه لمهندس الصيانة. يجب أن يكون الوصف منطقياً ولا يحتوي على أي مبالغات أو عبارات إنشائية. 

المعطيات:
- المستشفى طالبة الصيانة: $hospitalName
- اسم الجهاز الطبي: $deviceName
- نوع العطل المدخل: $faultType
- ملاحظات المستخدم المبكرة حول العطل: $initialDescription
$deviceDetailsStr

المطلوب:
اكتب فقرة وحيدة تتضمن ملخص المشكلة بشكل تقني دقيق يشمل المستشفى ومعلومات الجهاز المهمة، والعطل باختصار ليكون المهندس مستعداً للعمل. لا تقترح أبداً أي حلول ولا تكتب خطوات إصلاح ولا تكتب أي مقدمة أو خاتمة (مثل "إليك الوصف"). أخرج الوصف النهائي مباشرة باللغة العربية.
''';

      final response = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'llama-3.3-70b-versatile',
          'messages': [
            {'role': 'system', 'content': 'أنت مساعد ذكي للمهندسين يقوم بصياغة أوصاف المشاكل التقنية للأجهزة باحترافية عالية وبشكل مباشر ومختصر جداً.'},
            {'role': 'user', 'content': prompt}
          ],
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final responseBody = utf8.decode(response.bodyBytes);
        final data = jsonDecode(responseBody);
        return data['choices'][0]['message']['content'].toString().trim();
      } else {
        throw Exception('فشل في الاتصال بمزود الذكاء الاصطناعي: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('تعذر تحسين الوصف: $e');
    }
  }

  static Future<String> chatAboutDevices({
    required List<Map<String, dynamic>> devicesList,
    required String userMessage,
    required List<Map<String, String>> chatHistory,
  }) async {
    try {
      final String devicesStr = devicesList.map((d) {
        return "- ${d['name']} | القسم: ${d['department']} | الحالة: ${d['status']} | الرقم التسلسلي: ${d['serial_number']}";
      }).join('\n');

      final systemPrompt = '''
أنت مساعد ذكي ونظام خبير لإدارة الأجهزة الطبية في المستشفى.
مهمتك مساعدة مدير أو مهندس المستشفى والإجابة على أي استفسارات تتعلق بقائمة الأجهزة لديهم.
هذه هي قائمة الأجهزة الحالية في المستشفى وحالتها:
$devicesStr

قم بالإجابة على استفسار المستخدم بشكل مباشر ومختصر ومهني جداً.
''';

      final List<Map<String, String>> messages = [
        {'role': 'system', 'content': systemPrompt},
        ...chatHistory,
        {'role': 'user', 'content': userMessage}
      ];

      final response = await http.post(
        Uri.parse(_endpoint),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': 'llama-3.3-70b-versatile',
          'messages': messages,
          'temperature': 0.6,
        }),
      );

      if (response.statusCode == 200) {
        final responseBody = utf8.decode(response.bodyBytes);
        final data = jsonDecode(responseBody);
        return data['choices'][0]['message']['content'].toString().trim();
      } else {
        throw Exception('حدث خطأ في الاتصال بالذكاء الاصطناعي.');
      }
    } catch (e) {
      throw Exception('تعذر إرسال الاستفسار: $e');
    }
  }
}
