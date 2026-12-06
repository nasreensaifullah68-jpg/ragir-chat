import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

// اہم پیغاموں پر تارا (آپ کے فون میں محفوظ رہتے ہیں)
Future<void> addStar(String who, String text) async {
  try {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList('stars') ?? [];
    l.insert(
        0,
        jsonEncode({
          'w': who,
          't': text,
          'at': DateTime.now().millisecondsSinceEpoch
        }));
    await p.setStringList('stars', l.take(300).toList());
  } catch (_) {}
}

class StarsPage extends StatefulWidget {
  const StarsPage({super.key});

  @override
  State<StarsPage> createState() => _StarsPageState();
}

class _StarsPageState extends State<StarsPage> {
  List<Map<String, dynamic>> items = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      items = (p.getStringList('stars') ?? [])
          .map((e) => jsonDecode(e) as Map<String, dynamic>)
          .toList();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> remove(int i) async {
    items.removeAt(i);
    setState(() {});
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('stars', items.map(jsonEncode).toList());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: const Text('تارا لگے پیغام')),
      body: items.isEmpty
          ? const Center(
              child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                  'ابھی کوئی پیغام نہیں۔\nکسی پیغام کو دبائے رکھیں اور "تارا لگائیں" چنیں',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, color: Colors.black54)),
            ))
          : ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) => ListTile(
                tileColor: Colors.white,
                leading: const Icon(Icons.star, color: Color(0xFFFFB300)),
                title: Text('${items[i]['t']}',
                    style: const TextStyle(fontSize: 18)),
                subtitle: Text('${items[i]['w']}'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: '${items[i]['t']}'));
                  showMsg(context, 'کاپی ہو گیا');
                },
                trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => remove(i)),
              ),
            ),
    );
  }
}
