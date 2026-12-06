import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'main.dart';
import 'people.dart';
import 'darkpref.dart';

const _prefix = 'ragir:';

// میرا QR کوڈ + اسکین + کوڈ ہاتھ سے ڈالنا
class QrPage extends StatefulWidget {
  final String myName;
  const QrPage({super.key, required this.myName});

  @override
  State<QrPage> createState() => _QrPageState();
}

class _QrPageState extends State<QrPage> {
  bool scanning = false;
  bool busy = false;
  final codeCtl = TextEditingController();

  String get myCode => '$_prefix${FirebaseAuth.instance.currentUser!.uid}';

  @override
  void dispose() {
    codeCtl.dispose();
    super.dispose();
  }

  Future<void> handle(String raw) async {
    if (busy) return;
    var t = raw.trim();
    if (t.startsWith(_prefix)) t = t.substring(_prefix.length);
    if (t.isEmpty || t.contains('/') || t.length > 128) {
      showMsg(context, 'یہ رہگیر کا QR کوڈ نہیں ہے');
      return;
    }
    final me = FirebaseAuth.instance.currentUser!;
    if (t == me.uid) {
      showMsg(context, 'یہ آپ کا اپنا کوڈ ہے');
      return;
    }
    setState(() => busy = true);
    try {
      final s = await FirebaseFirestore.instance
          .collection('users')
          .where(FieldPath.documentId, isEqualTo: t)
          .limit(1)
          .get();
      if (!mounted) return;
      if (s.docs.isEmpty) {
        showMsg(context, 'یہ شخص نہیں ملا');
        setState(() => scanning = false);
      } else {
        setState(() => scanning = false);
        await openChatWith(context, widget.myName, s.docs.first);
      }
    } catch (e) {
      if (mounted) showMsg(context, 'کوڈ نہیں کھل سکا، دوبارہ کوشش کریں');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget myCard() {
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: green, width: 2)),
        child: NoInvert(child: QrImageView(
            data: myCode,
            size: 210,
            backgroundColor: Colors.white)),
      ),
      const SizedBox(height: 10),
      Text(widget.myName,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      const Text('دوست اسے اسکین کرے تو آپ سے چیٹ کھل جائے گی',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 15)),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: myCode));
          if (mounted) showMsg(context, 'میرا کوڈ کاپی ہو گیا');
        },
        icon: const Icon(Icons.copy, size: 18),
        label: const Text('میرا کوڈ کاپی کریں'),
      ),
    ]);
  }

  Widget scanner() {
    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 300,
          child: NoInvert(child: MobileScanner(
            onDetect: (capture) {
              for (final b in capture.barcodes) {
                final v = b.rawValue;
                if (v != null && v.isNotEmpty) {
                  handle(v);
                  break;
                }
              }
            },
            errorBuilder: (context, error) => const Center(
                child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'کیمرہ نہیں کھل سکا۔ سیٹنگ میں کیمرے کی اجازت دیں',
                  textAlign: TextAlign.center),
            )),
          )),
        ),
      ),
      const SizedBox(height: 8),
      TextButton(
          onPressed: () => setState(() => scanning = false),
          child: const Text('بند کریں')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: const Text('QR کوڈ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          myCard(),
          const Divider(height: 32),
          if (scanning)
            scanner()
          else
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46)),
              onPressed: () => setState(() => scanning = true),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('دوست کا QR اسکین کریں',
                  style: TextStyle(fontSize: 17)),
            ),
          const SizedBox(height: 16),
          const Text('یا دوست کا کوڈ یہاں پیسٹ کریں',
              style: TextStyle(fontSize: 15)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: codeCtl,
                decoration: InputDecoration(
                    hintText: 'ragir:...',
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10))),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
                onPressed: busy ? null : () => handle(codeCtl.text),
                icon: const Icon(Icons.arrow_forward, color: green)),
          ]),
        ],
      ),
    );
  }
}
