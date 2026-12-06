import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// پوری ایپ کی لکھائی کا سائز (ہر شخص اپنی مرضی کا رکھے)
final ValueNotifier<double> uiScale = ValueNotifier<double>(1.0);

Future<void> loadUiScale() async {
  try {
    final p = await SharedPreferences.getInstance();
    uiScale.value = p.getDouble('uiScale') ?? 1.0;
  } catch (_) {}
}

Future<void> setUiScale(double v) async {
  uiScale.value = v;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('uiScale', v);
  } catch (_) {}
}

// ایپ کے سائز کے لیے اوپر سے نیچے تک کا لپیٹنے والا ویجٹ
class UiScaleWrap extends StatelessWidget {
  final Widget child;
  const UiScaleWrap({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: uiScale,
      builder: (ctx, s, _) {
        final mq = MediaQuery.of(ctx);
        return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear(s)), child: child);
      },
    );
  }
}

void pickUiScale(BuildContext context) {
  const opts = <List<Object>>[
    ['چھوٹا (نوجوانوں کے لیے)', 0.88],
    ['عام', 1.0],
    ['بڑا (بزرگوں کے لیے)', 1.18],
    ['بہت بڑا', 1.32],
  ];
  showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ValueListenableBuilder<double>(
          valueListenable: uiScale,
          builder: (c, cur, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('ایپ کا سائز',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ),
              for (final o in opts)
                ListTile(
                  leading: Icon(
                      (cur - (o[1] as double)).abs() < 0.01
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: const Color(0xFF0F8A5F)),
                  title: Text(o[0] as String),
                  onTap: () {
                    setUiScale(o[1] as double);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    ),
  );
}
