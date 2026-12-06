import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'main.dart';

// بلڈ نمبر: بلڈ کرتے وقت خود بھر جاتا ہے (--dart-define=BUILD=...)
const int kBuild = int.fromEnvironment('BUILD', defaultValue: 0);

const _api =
    'https://api.github.com/repos/nasreensaifullah68-jpg/ragir-chat/releases/latest';
const _apk =
    'https://github.com/nasreensaifullah68-jpg/ragir-chat/releases/latest/download/Rahgeer-Chat.apk';
const _ch = MethodChannel('ragir/update');

// ایپ کے اندر اپڈیٹ: چیک، ڈاؤن لوڈ (فیصد + باقی وقت)، انسٹال
bool _asked = false;

// ایپ کھلنے پر: نیا ورژن ہو تو نیچے ایک پٹی دکھائیں
Future<void> promptUpdateIfNew(BuildContext context) async {
  if (_asked || kBuild == 0) return;
  _asked = true;
  try {
    final r =
        await http.get(Uri.parse(_api)).timeout(const Duration(seconds: 15));
    final tag = (jsonDecode(r.body)['tag_name'] as String?) ?? '';
    final n = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (n > kBuild && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 12),
        content: const Text('نیا ورژن آ گیا ہے'),
        action: SnackBarAction(
            label: 'اپڈیٹ',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const UpdatePage()))),
      ));
    }
  } catch (_) {}
}

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  int latest = 0;
  bool checking = false;
  bool downloading = false;
  bool readyInstall = false;
  bool failed = false;
  String info = '';
  double pct = 0;
  String eta = '';
  int? dlId;
  Timer? timer;
  int lastDone = 0;
  DateTime lastAt = DateTime.now();
  double speed = 0;

  @override
  void initState() {
    super.initState();
    check();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> check() async {
    setState(() {
      checking = true;
      info = '';
    });
    try {
      final r = await http
          .get(Uri.parse(_api))
          .timeout(const Duration(seconds: 15));
      final tag = (jsonDecode(r.body)['tag_name'] as String?) ?? '';
      latest = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (latest == 0) info = 'ورژن معلوم نہیں ہو سکا';
    } catch (_) {
      info = 'انٹرنیٹ چیک کریں، ورژن نہیں دیکھ سکے';
    }
    if (mounted) setState(() => checking = false);
  }

  bool get hasNew => latest > kBuild;

  String fmt(double secs) {
    final s = secs.round();
    if (s < 60) return '$s سیکنڈ';
    return '${s ~/ 60} منٹ ${s % 60} سیکنڈ';
  }

  Future<void> start() async {
    try {
      final id = await _ch.invokeMethod<int>('start', {'url': _apk});
      dlId = id;
      lastDone = 0;
      lastAt = DateTime.now();
      speed = 0;
      setState(() {
        failed = false;
        downloading = true;
        readyInstall = false;
        pct = 0;
        eta = '';
        info = '';
      });
      timer?.cancel();
      timer = Timer.periodic(const Duration(milliseconds: 800), (_) => poll());
    } catch (e) {
      final m = e.toString();
      if (mounted) {
        setState(() {
          failed = true;
          info = 'ڈاؤن لوڈ شروع نہیں ہو سکا: ${m.length > 90 ? m.substring(0, 90) : m}';
        });
      }
    }
  }

  // اگر ایپ خود ڈاؤن لوڈ نہ کر سکے تو براؤزر سے APK کھول دیں
  Future<void> viaBrowser() async {
    try {
      await launchUrl(Uri.parse(_apk), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) showMsg(context, 'براؤزر نہیں کھل سکا');
    }
  }

  Future<void> poll() async {
    if (dlId == null) return;
    try {
      final r = await _ch.invokeMethod<List<dynamic>>('progress', {'id': dlId});
      if (r == null || !mounted) return;
      final st = (r[0] as num).toInt();
      final done = (r[1] as num).toInt();
      final total = (r[2] as num).toInt();
      final now = DateTime.now();
      final dt = now.difference(lastAt).inMilliseconds / 1000.0;
      if (dt > 0 && done >= lastDone) {
        final inst = (done - lastDone) / dt;
        speed = speed == 0 ? inst : speed * 0.7 + inst * 0.3;
      }
      lastDone = done;
      lastAt = now;
      if (st == 8) {
        timer?.cancel();
        setState(() {
          downloading = false;
          readyInstall = true;
          pct = 100;
        });
        install();
      } else if (st == 16) {
        timer?.cancel();
        final why = r.length > 3 ? (r[3] as num).toInt() : 0;
        setState(() {
          downloading = false;
          failed = true;
          info = 'ڈاؤن لوڈ رک گیا (کوڈ $why)، دوبارہ کوشش کریں';
        });
      } else {
        setState(() {
          pct = total > 0 ? done * 100.0 / total : 0;
          eta = (speed > 1 && total > done)
              ? 'تقریباً ${fmt((total - done) / speed)} باقی'
              : 'وقت کا اندازہ لگ رہا ہے...';
        });
      }
    } catch (_) {}
  }

  Future<void> install() async {
    try {
      final r = await _ch.invokeMethod<String>('install', {'id': dlId});
      if (r == 'perm' && mounted) {
        showMsg(context,
            'اس ایپ کو "انسٹال کی اجازت" دیں، پھر واپس آ کر "انسٹال کریں" دبائیں');
      }
    } catch (_) {
      if (mounted) showMsg(context, 'انسٹال نہیں کھل سکا');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: const Text('ایپ اپڈیٹ')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          const SizedBox(height: 10),
          const Icon(Icons.system_update, size: 72, color: green),
          const SizedBox(height: 12),
          Text('آپ کا ورژن: ${kBuild == 0 ? 'نامعلوم' : kBuild}',
              style: const TextStyle(fontSize: 19)),
          const SizedBox(height: 6),
          if (checking)
            const Padding(
                padding: EdgeInsets.all(12), child: CircularProgressIndicator())
          else if (latest > 0)
            Text(
                hasNew || kBuild == 0
                    ? 'نیا ورژن موجود ہے: $latest'
                    : 'آپ کے پاس سب سے نیا ورژن ہے ✅',
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: green)),
          if (info.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(info, style: const TextStyle(color: Colors.red)),
            ),
          const SizedBox(height: 22),
          if (downloading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  value: pct / 100,
                  minHeight: 14,
                  color: green,
                  backgroundColor: const Color(0xFFD6F5E5)),
            ),
            const SizedBox(height: 10),
            Text('${pct.toStringAsFixed(0)}% ہو گیا',
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            Text(eta, style: const TextStyle(fontSize: 16)),
          ] else if (readyInstall)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50)),
              onPressed: install,
              icon: const Icon(Icons.install_mobile),
              label: const Text('انسٹال کریں', style: TextStyle(fontSize: 19)),
            )
          else ...[
            if (failed)
              OutlinedButton.icon(
                onPressed: viaBrowser,
                icon: const Icon(Icons.open_in_browser),
                label: const Text('براؤزر سے ڈاؤن لوڈ کریں'),
              ),
            if (!checking && latest > 0 && (hasNew || kBuild == 0))
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50)),
                onPressed: start,
                icon: const Icon(Icons.download),
                label: const Text('اپڈیٹ کریں', style: TextStyle(fontSize: 19)),
              ),
            TextButton(
                onPressed: checking ? null : check,
                child: const Text('دوبارہ چیک کریں')),
          ],
          const Spacer(),
          const Text(
              'اپڈیٹ سے آپ کی چیٹس اور اکاؤنٹ محفوظ رہتے ہیں۔ پہلی بار فون "انسٹال کی اجازت" مانگ سکتا ہے۔',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.black54)),
        ]),
      ),
    );
  }
}
