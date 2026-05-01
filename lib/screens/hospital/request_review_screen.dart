import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RequestReviewScreen extends StatefulWidget {
  final String requestId;
  final String engineerId;
  final String engineerName;

  const RequestReviewScreen({
    super.key,
    required this.requestId,
    required this.engineerId,
    required this.engineerName,
  });

  @override
  State<RequestReviewScreen> createState() => _RequestReviewScreenState();
}

class _RequestReviewScreenState extends State<RequestReviewScreen> {
  double rating = 5.0;
  final _commentController = TextEditingController();
  bool _isLoading = false;

  Future<void> _submitReview() async {
    setState(() => _isLoading = true);

    try {
      // 1. إضافة تقييم جديد في كوليكشن reviews
      await FirebaseFirestore.instance.collection('reviews').add({
        'request_id': widget.requestId,
        'engineer_id': widget.engineerId,
        'rating': rating,
        'comment': _commentController.text.trim(),
        'created_at': FieldValue.serverTimestamp(),
      });

      // 2. تحديث حالة الطلب ليكون مقيم
      await FirebaseFirestore.instance.collection('maintenance_requests').doc(widget.requestId).update({
        'status': 'reviewed',
      });

      // 3. تحديث تقييم المهندس الإجمالي في users كوليكشن
      final engDoc = await FirebaseFirestore.instance.collection('users').doc(widget.engineerId).get();
      if (engDoc.exists) {
        final data = engDoc.data()!;
        final currentRating = data['rating']?.toDouble() ?? 0.0;
        final ratingCount = data['rating_count']?.toInt() ?? 0;
        
        final newCount = ratingCount + 1;
        final newRating = ((currentRating * ratingCount) + rating) / newCount;

        await FirebaseFirestore.instance.collection('users').doc(widget.engineerId).update({
          'rating': newRating,
          'rating_count': newCount,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم إرسال التقييم بنجاح", textAlign: TextAlign.right), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("حدث خطأ: ${e.toString()}"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("تقييم خدمة الصيانة")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text("كيف كانت تجربتك مع المهندس؟", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 40)),
            const SizedBox(height: 10),
            Text("م. ${widget.engineerName}", style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 30),
            const Text("التقييم (1-5)"),
            Slider(
              value: rating,
              min: 1,
              max: 5,
              divisions: 4,
              label: rating.toString(),
              onChanged: (val) => setState(() => rating = val),
            ),
            TextField(
              controller: _commentController,
              textAlign: TextAlign.right,
              decoration: const InputDecoration(hintText: "اكتب رأيك هنا (اختياري)", border: OutlineInputBorder()),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: _isLoading 
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _submitReview,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    child: const Text("إرسال التقييم", style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}