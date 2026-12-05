import 'package:flutter/material.dart';
import 'main.dart';
import 'ui.dart';

class PolicyPage extends StatelessWidget {
  const PolicyPage({super.key});

  static const _items = [
    [
      'ہم کون سا ڈیٹا رکھتے ہیں',
      'آپ کا نام، جی میل، (اختیاری) فون نمبر، پروفائل تصویر، آپ کے پیغام، تصویریں، آوازیں، پوسٹیں، اور نوٹیفکیشن بھیجنے کے لیے فون کا ایک ٹوکن۔'
    ],
    [
      'کس لیے',
      'صرف ایپ چلانے کے لیے: لاگ اِن، چیٹ، کال، تلاش اور نوٹیفکیشن۔ ہم آپ کا ڈیٹا بیچتے نہیں۔'
    ],
    [
      'کہاں محفوظ ہوتا ہے',
      'Google Firebase (اکاؤنٹ اور پیغام)، Cloudinary (تصویریں)، Vercel (نوٹیفکیشن سرور) اور ایک ریلے سروس جو کال جوڑنے میں مدد کرتی ہے۔'
    ],
    [
      'آپ کا اختیار',
      'آپ خود چنتے ہیں کہ کون آپ کو ڈھونڈ سکے۔ نام اور نمبر اکاؤنٹ کی ترتیبات میں بدل سکتے ہیں۔ اکاؤنٹ کی ترتیبات میں اپنا اکاؤنٹ حذف بھی کر سکتے ہیں۔'
    ],
    [
      'نوٹ',
      'کال اور پیغام ایک دوسرے تک پہنچانے کے لیے سروسز سے گزرتے ہیں۔ اپنا پاسورڈ کسی کو نہ بتائیں۔'
    ],
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
        backgroundColor: green,
        foregroundColor: Colors.white,
        title: const Text('پرائیویسی پالیسی'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final it in _items)
            Card(
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(it[0],
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(it[1], style: const TextStyle(fontSize: 17)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
