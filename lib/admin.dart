import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'people.dart';

// کیا یہ شخص ایڈمن ہے؟ (admins/<uid> دستاویز فائر بیس کنسول سے ہاتھ سے بنتی ہے)
Future<bool> checkAdmin() async {
  final u = FirebaseAuth.instance.currentUser;
  if (u == null) return false;
  try {
    final s =
        await FirebaseFirestore.instance.collection('admins').doc(u.uid).get();
    return s.exists;
  } catch (_) {
    return false;
  }
}

Future<void> banUser(String uid, String name, String why) {
  final until = DateTime.now().add(const Duration(days: 90));
  return FirebaseFirestore.instance.collection('bans').doc(uid).set({
    'uid': uid,
    'name': name,
    'reason': why,
    'until': Timestamp.fromDate(until),
    'by': FirebaseAuth.instance.currentUser!.uid,
    'at': FieldValue.serverTimestamp(),
  });
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final q = TextEditingController();
  List<PersonDoc> found = [];
  final db = FirebaseFirestore.instance;

  Future<void> search() async {
    try {
      final r = await searchPeople(q.text);
      if (mounted) setState(() => found = r);
    } catch (_) {
      if (mounted) showMsg(context, 'تلاش نہیں ہو سکی');
    }
  }

  Future<void> act(Future<void> Function() job, String ok) async {
    try {
      await job();
      if (mounted) showMsg(context, ok);
    } catch (e) {
      if (mounted) showMsg(context, 'نہیں ہو سکا: $e');
    }
  }

  Widget reports() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('reports').where('status', isEqualTo: 'open').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return const Center(child: Text('آپ ایڈمن نہیں ہیں'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs.toList()
          ..sort((a, b) {
            final fa = a.data()['flag'] == true ? 1 : 0;
            final fb = b.data()['flag'] == true ? 1 : 0;
            return fb - fa;
          });
        if (docs.isEmpty) return const Center(child: Text('کوئی رپورٹ نہیں'));
        return ListView(padding: const EdgeInsets.all(10), children: [
          for (final d in docs)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (d.data()['flag'] == true)
                    const Text('⚠ مشکوک الفاظ ملے',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  Text('گروپ: ${d.data()['groupName'] ?? ''}'),
                  Text('جس پر الزام: ${d.data()['accusedName'] ?? ''}'),
                  Text('رپورٹ کرنے والا: ${d.data()['reporterName'] ?? ''}'),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    color: const Color(0xFFFFF3E0),
                    child: Text('${d.data()['text'] ?? ''}',
                        style: const TextStyle(fontSize: 18)),
                  ),
                  Wrap(spacing: 6, children: [
                    TextButton(
                      onPressed: () => act(() async {
                        await banUser(d.data()['accused'] as String,
                            '${d.data()['accusedName'] ?? ''}', 'رپورٹ');
                        await d.reference.update({'status': 'banned'});
                      }, '3 مہینے کے لیے بین ہو گیا'),
                      child: const Text('3 ماہ بین'),
                    ),
                    TextButton(
                      onPressed: () => act(() async {
                        try {
                          await db
                              .collection('groups')
                              .doc(d.data()['groupId'] as String)
                              .collection('messages')
                              .doc(d.data()['msgId'] as String)
                              .delete();
                        } catch (_) {}
                        await d.reference.update({'status': 'deleted'});
                      }, 'پیغام حذف'),
                      child: const Text('پیغام حذف'),
                    ),
                    TextButton(
                      onPressed: () => act(
                          () => d.reference.update({'status': 'ignored'}), 'ختم'),
                      child: const Text('رپورٹ ختم'),
                    ),
                  ]),
                ]),
              ),
            ),
        ]);
      },
    );
  }

  Widget bans() {
    return ListView(padding: const EdgeInsets.all(10), children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: q,
            decoration: const InputDecoration(
                hintText: 'نام / جی میل / نمبر سے ڈھونڈیں', isDense: true),
          ),
        ),
        IconButton(onPressed: search, icon: const Icon(Icons.search, color: green)),
      ]),
      for (final p in found)
        ListTile(
          title: Text('${p.data()['name'] ?? ''}'),
          subtitle: Text('${p.data()['email'] ?? ''}'),
          trailing: TextButton(
            onPressed: () => act(
                () => banUser(p.id, '${p.data()['name'] ?? ''}', 'ایڈمن'),
                '3 مہینے کے لیے بین'),
            child: const Text('بین'),
          ),
        ),
      const Divider(),
      const Text('بین لوگ', style: TextStyle(fontWeight: FontWeight.bold)),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db.collection('bans').snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return const Text('کوئی بین نہیں');
          return Column(children: [
            for (final d in docs)
              ListTile(
                title: Text('${d.data()['name'] ?? d.id}'),
                subtitle: Text(
                    'تک: ${((d.data()['until'] as Timestamp?)?.toDate() ?? DateTime.now()).toString().substring(0, 10)}'),
                trailing: TextButton(
                  onPressed: () => act(() => d.reference.delete(), 'ان بین ہو گیا'),
                  child: const Text('ان بین'),
                ),
              ),
          ]);
        },
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: softBg,
        appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: const Text('ایڈمن'),
          bottom: const TabBar(
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [Tab(text: 'رپورٹیں'), Tab(text: 'بین / ان بین')]),
        ),
        body: TabBarView(children: [reports(), bans()]),
      ),
    );
  }
}
