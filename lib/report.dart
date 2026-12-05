import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'main.dart';

// رپورٹ کی وجہ پوچھنا (nullable: منسوخ کرنے پر null)
Future<String?> askReason(BuildContext context) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('رپورٹ کریں'),
      content: TextField(
        controller: c,
        maxLength: 200,
        maxLines: 3,
        decoration: const InputDecoration(
            hintText: 'کیا غلط ہے؟ مختصر لکھیں (اختیاری)'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('رد')),
        TextButton(
            onPressed: () => Navigator.pop(context, c.text.trim()),
            child: const Text('رپورٹ بھیجیں')),
      ],
    ),
  );
}

// دو لوگوں کی چیٹ میں رپورٹ: ایپ کے مالک (ایڈمن) کو جاتی ہے
Future<void> reportChatMsg(BuildContext context,
    {required String chatId,
    required String accusedId,
    required String accusedName,
    required String msgId,
    required Map<String, dynamic> m}) async {
  final why = await askReason(context);
  if (why == null) return;
  final me = FirebaseAuth.instance.currentUser!;
  try {
    await FirebaseFirestore.instance.collection('reports').add({
      'reporter': me.uid,
      'reporterName': me.displayName ?? '',
      'accused': accusedId,
      'accusedName': accusedName,
      'text': ((m['text'] as String?) ?? '').isEmpty
          ? '[فوٹو / آواز]  $why'
          : '${m['text']}  ($why)',
      'chatId': chatId,
      'msgId': msgId,
      'groupName': 'ذاتی چیٹ',
      'status': 'open',
      'at': FieldValue.serverTimestamp(),
    });
    if (context.mounted) showMsg(context, 'رپورٹ بھیج دی گئی');
  } catch (_) {
    if (context.mounted) showMsg(context, 'رپورٹ نہیں جا سکی');
  }
}
