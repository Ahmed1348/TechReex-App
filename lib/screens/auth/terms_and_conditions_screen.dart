import 'package:flutter/material.dart';

class TermsAndConditionsScreen extends StatelessWidget {
  const TermsAndConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('الشروط والأحكام', style: TextStyle(color: Color(0xFF1E3A8A), fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(25.0),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'مرحباً بكم في منصة TechReex. باستخدامك لهذا التطبيق، فإنك توافق على الالتزام بالشروط والأحكام التالية. يرجى قراءتها بعناية.',
                style: TextStyle(fontSize: 15, color: Colors.black87, height: 1.6),
              ),
              const SizedBox(height: 25),

              _buildSectionTitle('البند الأول: طبيعة الخدمة'),
              _buildParagraph(
                  'منصة TechReex هي وسيط إلكتروني يجمع بين منشآت الرعاية الصحية (طالبي الخدمة) ومهندسي أو شركات صيانة الأجهزة الطبية (مقدمي الخدمة)، ولا تتحمل المنصة أي مسؤولية عن جودة الخدمة المقدمة خارج إطار ما يتم الاتفاق عليه داخل التطبيق.'),

              _buildSectionTitle('البند الثاني: التزامات مقدم الخدمة (المهندس/الشركة)'),
              _buildBulletPoint('الالتزام بالمصداقية في توضيح التخصصات والخبرات ورفع الشهادات الحقيقية.'),
              _buildBulletPoint('تقديم خدمات الصيانة للمنشآت الطبية بأعلى معايير الجودة والمهنية.'),
              _buildBulletPoint('الحفاظ على أسرار المنشآت الطبية وخصوصية بيانات المرضى والأجهزة.'),

              _buildSectionTitle('البند الثالث: التزامات طالب الخدمة (المستشفى/العيادة)'),
              _buildBulletPoint('توضيح تفاصيل الأعطال بدقة لتسهيل مهمة المهندس.'),
              _buildBulletPoint('الالتزام بدفع المستحقات المالية للمهندس بناءً على العرض المتفق عليه داخل المنصة.'),
              _buildBulletPoint('تقييم المهندس بموضوعية وحياد بعد انتهاء الخدمة.'),

              _buildSectionTitle('البند الرابع: نظام العروض والمدفوعات'),
              _buildBulletPoint('يتم الاتفاق على قيمة الصيانة من خلال نظام العروض المتاح داخل المنصة.'),
              _buildBulletPoint('يلتزم الطرفان باستخدام خاصية الدردشة لتوثيق الاتفاقيات قبل البدء بأي أعمال صيانة.'),

              _buildSectionTitle('البند الخامس: حفظ الحقوق والمنازعات'),
              _buildBulletPoint('في حال نشوب خلاف بين الطرفين، يتم الرجوع لإدارة التطبيق (الدعم الفني) لحل النزاع بناءً على المحادثات الموثقة.'),
              _buildBulletPoint('يحق للإدارة حظر أو تعليق أي حساب يثبت تلاعبه أو مخالفته لهذه الشروط.'),

              const SizedBox(height: 40),
              Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5D8BF4),
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('رجوع', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E3A8A)),
      ),
    );
  }

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.6),
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, right: 10.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 16, color: Color(0xFF5D8BF4), fontWeight: FontWeight.bold)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, color: Colors.black87, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
