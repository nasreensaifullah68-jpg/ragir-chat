import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

// چیٹ کی پس منظر والا رنگ (پسند یاد رہتی ہے)
final ValueNotifier<Color> chatBg = ValueNotifier<Color>(softBg);

const _choices = <int>[
  0xFFF4FBF7, // ہلکا ہرا (پہلے والا)
  0xFFFFF8E1, // کریم
  0xFFE3F2FD, // ہلکا نیلا
  0xFFFCE4EC, // ہلکا گلابی
  0xFFEDE7F6, // ہلکا جامنی
  0xFFECEFF1, // ہلکا سرمئی
  0xFFFFFFFF, // سفید
];

Future<void> loadWallpaper() async {
  try {
    final p = await SharedPreferences.getInstance();
    final v = p.getInt('chatBg');
    if (v != null) chatBg.value = Color(v);
  } catch (_) {}
}

Future<void> _save(int v) async {
  chatBg.value = Color(v);
  try {
    final p = await SharedPreferences.getInstance();
    await p.setInt('chatBg', v);
  } catch (_) {}
}

void pickWallpaper(BuildContext context) {
  showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('چیٹ کا رنگ چنیں',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            Wrap(spacing: 14, runSpacing: 14, children: [
              for (final c in _choices)
                GestureDetector(
                  onTap: () {
                    _save(c);
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: chatBg.value.value == c
                              ? green
                              : Colors.black26,
                          width: chatBg.value.value == c ? 3 : 1),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      ),
    ),
  );
}
