import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ڈارک موڈ: سارے رنگ الٹ کر (روشنی ↔ اندھیرا) رنگت واپس گھما دی جاتی ہے۔
// تصویر، ویڈیو، کیمرہ اور QR پر یہی فلٹر دوبارہ لگا کر اصل رنگ لوٹا دیے جاتے ہیں۔
final ValueNotifier<bool> darkMode = ValueNotifier<bool>(false);

Future<void> loadDark() async {
  try {
    final p = await SharedPreferences.getInstance();
    darkMode.value = p.getBool('dark') ?? false;
  } catch (_) {}
}

Future<void> setDark(bool v) async {
  darkMode.value = v;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark', v);
  } catch (_) {}
}

const ColorFilter kDarkFilter = ColorFilter.matrix(<double>[
  0.574, -1.430, -0.144, 0, 255, //
  -0.426, -0.430, -0.144, 0, 255, //
  -0.426, -1.430, 0.856, 0, 255, //
  0, 0, 0, 1, 0,
]);

class _Fixed extends InheritedWidget {
  const _Fixed({required super.child});

  static bool inside(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<_Fixed>() != null;

  @override
  bool updateShouldNotify(_Fixed old) => false;
}

// پوری ایپ پر ڈارک فلٹر (جب ڈارک موڈ چالو ہو)
class DarkWrap extends StatelessWidget {
  final Widget child;
  const DarkWrap({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkMode,
      builder: (_, d, __) =>
          d ? ColorFiltered(colorFilter: kDarkFilter, child: child) : child,
    );
  }
}

// فوٹو، ویڈیو وغیرہ کو الٹنے سے بچاتا ہے
class NoInvert extends StatelessWidget {
  final Widget child;
  const NoInvert({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkMode,
      builder: (ctx, d, __) {
        if (!d || _Fixed.inside(ctx)) return child;
        return ColorFiltered(
            colorFilter: kDarkFilter, child: _Fixed(child: child));
      },
    );
  }
}
