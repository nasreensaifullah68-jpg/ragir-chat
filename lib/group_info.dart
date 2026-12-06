import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'darkpref.dart';

// گروپ کی معلومات: ممبر، شامل کرنا، چھوڑنا، لنک، ایڈمن کی ترتیبیں
class GroupInfoPage extends StatelessWidget {
  final String groupId;
  final String myName;
  const GroupInfoPage({super.key, required this.groupId, required this.myName});

  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.collection('groups').doc(groupId);

  Future<void> leave(BuildContext context, Map<String, dynamic> g) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('گروپ چھوڑیں؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('نہیں')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('چھوڑ دیں')),
        ],
      ),
    );
    if (ok != true) return;
    final admins = List<String>.from(g['admins'] ?? []);
    final members = List<String>.from(g['members'] ?? []);
    try {
      final data = <String, dynamic>{
        'members': FieldValue.arrayRemove([me]),
      };
      if (admins.contains(me)) {
        data['admins'] = FieldValue.arrayRemove([me]);
        final rest = members.where((x) => x != me).toList();
        if (admins.length == 1 && rest.isNotEmpty) {
          data['admins'] = [rest.first];
        }
      }
      if (members.length <= 1) {
        await ref.delete();
      } else {
        await ref.update(data);
      }
      if (context.mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (_) {
      if (context.mounted) showMsg(context, 'گروپ نہیں چھوڑ سکے');
    }
  }

  Future<void> addPeople(BuildContext context, Map<String, dynamic> g) async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    final inGroup = List<String>.from(g['members'] ?? []);
    final people = <String, String>{};
    try {
      final s = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: me)
          .get();
      for (final d in s.docs) {
        final ids = List<String>.from(d.data()['participants'] ?? []);
        final names = Map<String, dynamic>.from(d.data()['names'] ?? {});
        for (final id in ids) {
          if (id != me && !inGroup.contains(id)) {
            people[id] = (names[id] as String?) ?? 'نامعلوم';
          }
        }
      }
    } catch (_) {}
    if (!context.mounted) return;
    if (people.isEmpty) {
      showMsg(context, 'شامل کرنے کے لیے کوئی نیا ساتھی نہیں');
      return;
    }
    final picked = <String>{};
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('ساتھی شامل کریں'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              for (final e in people.entries)
                CheckboxListTile(
                  title: Text(e.value),
                  value: picked.contains(e.key),
                  onChanged: (v) => set(
                      () => v == true ? picked.add(e.key) : picked.remove(e.key)),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('رد')),
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('شامل کریں')),
          ],
        ),
      ),
    );
    if (go != true || picked.isEmpty) return;
    try {
      await ref.update({
        'members': FieldValue.arrayUnion(picked.toList()),
        for (final p in picked) 'names.$p': people[p],
      });
    } catch (_) {
      if (context.mounted) showMsg(context, 'شامل نہیں ہو سکے');
    }
  }

  // گروپ کے ایڈمن کو آئی ہوئی رپورٹیں
  Widget reportsBox(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: ref
          .collection('reports')
          .where('status', isEqualTo: 'open')
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text('رپورٹیں (${docs.length})',
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Colors.red)),
          ),
          for (final d in docs)
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (d.data()['flag'] == true)
                        const Text('⚠ مشکوک الفاظ',
                            style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold)),
                      Text('${d.data()['accusedName'] ?? ''} کے بارے میں',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('رپورٹ کرنے والا: ${d.data()['reporterName'] ?? ''}'),
                      if (((d.data()['reason'] as String?) ?? '').isNotEmpty)
                        Text('وجہ: ${d.data()['reason']}'),
                      if (((d.data()['text'] as String?) ?? '').isNotEmpty)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.all(8),
                          color: const Color(0xFFFFF3E0),
                          child: Text('${d.data()['text']}',
                              style: const TextStyle(fontSize: 17)),
                        ),
                      if ((d.data()['imageUrl'] as String?) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: NoInvert(child: Image.network(d.data()['imageUrl'] as String,
                              height: 140,
                              errorBuilder: (_, __, ___) =>
                                  const Text('فوٹو نہیں کھل سکی'))),
                        ),
                      Wrap(spacing: 4, children: [
                        TextButton(
                          onPressed: () async {
                            try {
                              await ref
                                  .collection('messages')
                                  .doc(d.data()['msgId'] as String)
                                  .delete();
                            } catch (_) {}
                            await d.reference.update({'status': 'deleted'});
                          },
                          child: const Text('پیغام حذف'),
                        ),
                        TextButton(
                          onPressed: () async {
                            try {
                              final a = d.data()['accused'] as String;
                              await ref.update({
                                'members': FieldValue.arrayRemove([a]),
                                'admins': FieldValue.arrayRemove([a]),
                              });
                              await d.reference.update({'status': 'removed'});
                            } catch (_) {
                              if (context.mounted) {
                                showMsg(context, 'نکال نہیں سکے');
                              }
                            }
                          },
                          child: const Text('گروپ سے نکالیں'),
                        ),
                        TextButton(
                          onPressed: () =>
                              d.reference.update({'status': 'ignored'}),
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

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: const Text('گروپ کی معلومات')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, snap) {
          final g = snap.data?.data();
          if (g == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final members = List<String>.from(g['members'] ?? []);
          final admins = List<String>.from(g['admins'] ?? []);
          final names = Map<String, dynamic>.from(g['names'] ?? {});
          final isAdmin = admins.contains(me);
          final canAdd = isAdmin || g['memberAdd'] != 'admins';
          return ListView(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text((g['name'] as String?) ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
            ),
            if (isAdmin)
              Card(
                color: Colors.white,
                child: Column(children: [
                  SwitchListTile(
                    activeColor: green,
                    title: const Text('ممبر بھی ساتھی شامل کر سکیں'),
                    value: g['memberAdd'] != 'admins',
                    onChanged: (v) =>
                        ref.update({'memberAdd': v ? 'all' : 'admins'}),
                  ),
                  SwitchListTile(
                    activeColor: green,
                    title: const Text('لنک سے شامل ہونے کی اجازت'),
                    value: g['linkOn'] != false,
                    onChanged: (v) => ref.update({'linkOn': v}),
                  ),
                ]),
              ),
            if (isAdmin) reportsBox(context),
            if (g['linkOn'] != false)
              ListTile(
                tileColor: Colors.white,
                leading: const Icon(Icons.link, color: green),
                title: const Text('گروپ کا لنک کاپی کریں'),
                onTap: () async {
                  await Clipboard.setData(
                      ClipboardData(text: 'ragirgroup:$groupId'));
                  if (context.mounted) showMsg(context, 'لنک کاپی ہو گیا');
                },
              ),
            if (canAdd)
              ListTile(
                tileColor: Colors.white,
                leading: const Icon(Icons.person_add, color: green),
                title: const Text('ساتھی شامل کریں'),
                onTap: () => addPeople(context, g),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text('${members.length} ممبر',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            for (final id in members)
              ListTile(
                tileColor: Colors.white,
                leading: const Icon(Icons.person),
                title: Text(id == me
                    ? 'آپ'
                    : ((names[id] as String?) ?? 'نامعلوم')),
                subtitle: admins.contains(id) ? const Text('ایڈمن') : null,
                trailing: (isAdmin && id != me)
                    ? PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'remove') {
                            ref.update({
                              'members': FieldValue.arrayRemove([id]),
                              'admins': FieldValue.arrayRemove([id]),
                            });
                          } else if (v == 'admin') {
                            ref.update({
                              'admins': FieldValue.arrayUnion([id])
                            });
                          }
                        },
                        itemBuilder: (_) => [
                          if (!admins.contains(id))
                            const PopupMenuItem(
                                value: 'admin', child: Text('ایڈمن بنائیں')),
                          const PopupMenuItem(
                              value: 'remove', child: Text('گروپ سے نکالیں')),
                        ],
                      )
                    : null,
              ),
            const SizedBox(height: 14),
            ListTile(
              tileColor: Colors.white,
              leading: const Icon(Icons.exit_to_app, color: Colors.red),
              title: const Text('گروپ چھوڑیں',
                  style: TextStyle(color: Colors.red)),
              onTap: () => leave(context, g),
            ),
            const SizedBox(height: 30),
          ]);
        },
      ),
    );
  }
}
