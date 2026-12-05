import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'main.dart';

// "میرا حال": ایک چھوٹی سی لائن جو دوسروں کو دکھتی ہے
class BioPage extends StatefulWidget {
  const BioPage({super.key});

  @override
  State<BioPage> createState() => _BioPageState();
}

class _BioPageState extends State<BioPage> {
  final c = TextEditingController();
  bool saving = false;
  final uid = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    FirebaseFirestore.instance.collection('users').doc(uid).get().then((s) {
      if (mounted) c.text = (s.data()?['bio'] as String?) ?? '';
    }).catchError((_) {});
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() => saving = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set({'bio': c.text.trim()}, SetOptions(merge: true));
      if (mounted) {
        showMsg(context, 'محفوظ ہو گیا');
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        showMsg(context, 'محفوظ نہیں ہوا');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: const Text('میرا حال')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          TextField(
            controller: c,
            maxLength: 80,
            decoration: InputDecoration(
                hintText: 'مثلاً: مصروف ہوں / دعا میں یاد رکھیں',
                filled: true,
                fillColor: Colors.white,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(46)),
            onPressed: saving ? null : save,
            child: const Text('محفوظ کریں', style: TextStyle(fontSize: 18)),
          ),
        ]),
      ),
    );
  }
}
