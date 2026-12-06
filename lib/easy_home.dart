import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'avatar.dart';
import 'call.dart';
import 'chat.dart';
import 'main.dart';

// آسان موڈ: بڑے بٹن، بڑی تصویر، ایک دبائیں تو چیٹ یا کال
class EasyHome extends StatelessWidget {
  const EasyHome({super.key});

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
        toolbarHeight: 74,
        backgroundColor: green,
        foregroundColor: Colors.white,
        title: const Text('آسان موڈ',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .where('participants', arrayContains: me)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs.toList()
            ..sort((a, b) {
              final ta = a.data()['updatedAt'] as Timestamp?;
              final tb = b.data()['updatedAt'] as Timestamp?;
              return (tb?.millisecondsSinceEpoch ?? 0)
                  .compareTo(ta?.millisecondsSinceEpoch ?? 0);
            });
          if (docs.isEmpty) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('ابھی کوئی چیٹ نہیں۔\nپہلے عام موڈ میں کسی کو ڈھونڈیں',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 24)),
            ));
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final d in docs) _tile(context, me, d),
          ]);
        },
      ),
    );
  }

  Widget _tile(BuildContext context, String me,
      QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final ids = List<String>.from(d.data()['participants'] ?? []);
    final other = ids.firstWhere((x) => x != me, orElse: () => me);
    final names = Map<String, dynamic>.from(d.data()['names'] ?? {});
    final name = (names[other] as String?) ?? 'نامعلوم';
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ChatScreen(chatId: d.id, otherName: name))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            UserAvatar(uid: other, name: name, radius: 38),
            const SizedBox(width: 14),
            Expanded(
              child: Text(name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.bold)),
            ),
            GestureDetector(
              onTap: () => CallService.instance.startCall(other, name),
              child: const CircleAvatar(
                  radius: 32,
                  backgroundColor: green,
                  child: Icon(Icons.call, color: Colors.white, size: 34)),
            ),
          ]),
        ),
      ),
    );
  }
}
