import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'fontpref.dart';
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

// گروپ کی چیٹ (ابھی صرف لکھے ہوئے پیغام)
class GroupChatScreen extends StatefulWidget {
  final String groupId;
  final String name;
  final String myName;
  const GroupChatScreen(
      {super.key,
      required this.groupId,
      required this.name,
      required this.myName});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final ctl = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!;

  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.collection('groups').doc(widget.groupId);

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final t = ctl.text.trim();
    if (t.isEmpty) return;
    ctl.clear();
    try {
      await ref.collection('messages').add({
        'text': t,
        'senderId': me.uid,
        'senderName': widget.myName,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await ref.update({
        'lastMessage': '${widget.myName}: $t',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (mounted) showMsg(context, 'پیغام نہیں گیا: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
          backgroundColor: green,
          foregroundColor: Colors.white,
          title: Text(widget.name)),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ref
                .collection('messages')
                .orderBy('createdAt', descending: true)
                .limit(200)
                .snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snap.data!.docs;
              return ValueListenableBuilder<double>(
                valueListenable: typeSize,
                builder: (_, sz, __) => ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(10),
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final m = docs[i].data();
                    final mine = m['senderId'] == me.uid;
                    return Align(
                      alignment:
                          mine ? Alignment.centerLeft : Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.78),
                        decoration: BoxDecoration(
                            color: mine
                                ? const Color(0xFFD6F5E5)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(12)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!mine)
                                Text((m['senderName'] as String?) ?? '',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: green)),
                              Text((m['text'] as String?) ?? '',
                                  style: TextStyle(fontSize: sz)),
                            ]),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: ctl,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                      hintText: 'پیغام لکھیں',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22))),
                ),
              ),
              const SizedBox(width: 6),
              CircleAvatar(
                backgroundColor: green,
                child: IconButton(
                    onPressed: send,
                    icon: const Icon(Icons.send, color: Colors.white, size: 20)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
