import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'group_chat.dart';
import 'main.dart';

// نیا گروپ بنانا: اپنی چیٹس والے لوگوں میں سے چنیں
class CreateGroupPage extends StatefulWidget {
  final String myName;
  const CreateGroupPage({super.key, required this.myName});

  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final nameCtl = TextEditingController();
  final picked = <String>{};
  Map<String, String> people = {};
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    nameCtl.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final me = FirebaseAuth.instance.currentUser!.uid;
    try {
      final s = await FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: me)
          .get();
      final m = <String, String>{};
      for (final d in s.docs) {
        final ids = List<String>.from(d.data()['participants'] ?? []);
        final names = Map<String, dynamic>.from(d.data()['names'] ?? {});
        for (final id in ids) {
          if (id != me) m[id] = (names[id] as String?) ?? 'نامعلوم';
        }
      }
      people = m;
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> create() async {
    final name = nameCtl.text.trim();
    if (name.isEmpty) {
      showMsg(context, 'گروپ کا نام لکھیں');
      return;
    }
    if (picked.isEmpty) {
      showMsg(context, 'کم از کم ایک ساتھی چنیں');
      return;
    }
    final me = FirebaseAuth.instance.currentUser!.uid;
    setState(() => saving = true);
    try {
      final ids = [me, ...picked];
      final ref = await FirebaseFirestore.instance.collection('groups').add({
        'name': name,
        'owner': me,
        'members': ids,
        'admins': [me],
        'memberAdd': 'all',
        'linkOn': true,
        'names': {me: widget.myName, for (final p in picked) p: people[p]},
        'lastMessage': '',
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => GroupChatScreen(
              groupId: ref.id, name: name, myName: widget.myName)));
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        showMsg(context, 'گروپ نہیں بنا: $e');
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
          title: const Text('نیا گروپ')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: nameCtl,
                  maxLength: 40,
                  decoration: InputDecoration(
                      hintText: 'گروپ کا نام',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10))),
                ),
              ),
              Expanded(
                child: people.isEmpty
                    ? const Center(
                        child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                            'پہلے کسی سے چیٹ شروع کریں، پھر اسے گروپ میں ڈال سکیں گے',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 18)),
                      ))
                    : ListView(children: [
                        for (final e in people.entries)
                          CheckboxListTile(
                            activeColor: green,
                            title: Text(e.value,
                                style: const TextStyle(fontSize: 19)),
                            value: picked.contains(e.key),
                            onChanged: (v) => setState(() =>
                                v == true ? picked.add(e.key) : picked.remove(e.key)),
                          ),
                      ]),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46)),
                  onPressed: saving ? null : create,
                  child: Text(saving ? '...' : 'گروپ بنائیں',
                      style: const TextStyle(fontSize: 18)),
                ),
              ),
            ]),
    );
  }
}

// گروپوں کی فہرست (چیٹس کے "گروپ" ٹیب میں)
class GroupList extends StatelessWidget {
  final String myId;
  final String myName;
  final String query;
  const GroupList(
      {super.key,
      required this.myId,
      required this.myName,
      required this.query});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      ListTile(
        tileColor: Colors.white,
        leading: const CircleAvatar(
            backgroundColor: green,
            child: Icon(Icons.group_add, color: Colors.white)),
        title: const Text('نیا گروپ بنائیں', style: TextStyle(fontSize: 18)),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CreateGroupPage(myName: myName))),
      ),
      ListTile(
        tileColor: Colors.white,
        leading: const CircleAvatar(
            backgroundColor: Color(0xFF1E88E5),
            child: Icon(Icons.link, color: Colors.white)),
        title: const Text('لنک سے گروپ میں شامل ہوں',
            style: TextStyle(fontSize: 18)),
        onTap: () => joinByLink(context, myName),
      ),
      const Divider(height: 1),
      Expanded(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('groups')
              .where('members', arrayContains: myId)
              .snapshots(),
          builder: (context, snap) {
            if (snap.hasError) {
              return const Center(child: Text('گروپ نہیں کھل سکے'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snap.data!.docs
                .where((d) =>
                    query.isEmpty ||
                    ((d.data()['name'] as String?) ?? '').contains(query))
                .toList()
              ..sort((a, b) {
                final ta = a.data()['updatedAt'] as Timestamp?;
                final tb = b.data()['updatedAt'] as Timestamp?;
                return (tb?.millisecondsSinceEpoch ?? 0)
                    .compareTo(ta?.millisecondsSinceEpoch ?? 0);
              });
            if (docs.isEmpty) {
              return const Center(
                  child: Text('ابھی کوئی گروپ نہیں',
                      style: TextStyle(fontSize: 20, color: Colors.black54)));
            }
            return ListView(children: [
              for (final d in docs)
                ListTile(
                  tileColor: Colors.white,
                  leading: const CircleAvatar(
                      backgroundColor: green,
                      child: Icon(Icons.group, color: Colors.white)),
                  title: Text((d.data()['name'] as String?) ?? '',
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      ((d.data()['lastMessage'] as String?) ?? '').isEmpty
                          ? '${(d.data()['members'] as List?)?.length ?? 0} ممبر'
                          : (d.data()['lastMessage'] as String),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => GroupChatScreen(
                          groupId: d.id,
                          name: (d.data()['name'] as String?) ?? '',
                          myName: myName))),
                ),
            ]);
          },
        ),
      ),
    ]);
  }
}


// لنک پیسٹ کر کے گروپ میں شامل ہونا
Future<void> joinByLink(BuildContext context, String myName) async {
  final c = TextEditingController();
  final raw = await showDialog<String>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('گروپ کا لنک پیسٹ کریں'),
      content: TextField(
          controller: c,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: 'ragirgroup:...')),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('رد')),
        TextButton(
            onPressed: () => Navigator.pop(context, c.text),
            child: const Text('شامل ہوں')),
      ],
    ),
  );
  if (raw == null || !context.mounted) return;
  var id = raw.trim();
  if (id.startsWith('ragirgroup:')) id = id.substring(11);
  if (id.isEmpty || id.contains('/')) {
    showMsg(context, 'لنک درست نہیں');
    return;
  }
  final me = FirebaseAuth.instance.currentUser!.uid;
  try {
    final ref = FirebaseFirestore.instance.collection('groups').doc(id);
    final g = await ref.get();
    if (!g.exists) {
      if (context.mounted) showMsg(context, 'یہ گروپ نہیں ملا');
      return;
    }
    final members = List<String>.from(g.data()?['members'] ?? []);
    if (!members.contains(me)) {
      if (g.data()?['linkOn'] == false) {
        if (context.mounted) showMsg(context, 'اس گروپ کا لنک بند ہے');
        return;
      }
      await ref.update({
        'members': FieldValue.arrayUnion([me]),
        'names.$me': myName,
      });
    }
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => GroupChatScreen(
            groupId: id,
            name: (g.data()?['name'] as String?) ?? '',
            myName: myName)));
  } catch (e) {
    if (context.mounted) showMsg(context, 'شامل نہیں ہو سکے');
  }
}
