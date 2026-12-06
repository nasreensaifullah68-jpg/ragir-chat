import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'avatar.dart';
import 'cloud.dart';
import 'fontpref.dart';
import 'main.dart';
import 'post_actions.dart';
import 'ui.dart';
import 'darkpref.dart';

String _when(Timestamp? t) {
  if (t == null) return '';
  final d = t.toDate();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}  ${two(d.day)}/${two(d.month)}/${d.year}';
}

class FeedScreen extends StatefulWidget {
  final String name;
  const FeedScreen({super.key, required this.name});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  int limit = 20;
  int shown = 0;
  final sc = ScrollController();

  @override
  void initState() {
    super.initState();
    sc.addListener(() {
      if (sc.hasClients &&
          sc.position.pixels > sc.position.maxScrollExtent - 300 &&
          shown >= limit &&
          mounted) {
        setState(() => limit += 20);
      }
    });
  }

  @override
  void dispose() {
    sc.dispose();
    super.dispose();
  }

  void compose() {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => NewFeedPost(name: widget.name)));
  }

  @override
  Widget build(BuildContext context) {
    final myId = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Column(
      children: [
        Container(
          color: green,
          padding: const EdgeInsets.fromLTRB(14, 34, 14, 10),
          width: double.infinity,
          child: const Text('میڈیا',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ),
        InkWell(
          onTap: compose,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                UserAvatar(uid: myId, name: widget.name, radius: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: softBg,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Text('کچھ لکھیں یا تصویر لگائیں...',
                        style: TextStyle(fontSize: 16, color: Colors.black54)),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.photo_library, color: green),
              ],
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('feed')
                .orderBy('ts', descending: true)
                .limit(limit)
                .snapshots(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(child: Text('خرابی: ${snap.error}'));
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snap.data!.docs;
              shown = docs.length;
              if (docs.isEmpty) {
                return const Center(
                    child: Text('ابھی کوئی پوسٹ نہیں، پہلی پوسٹ آپ لگائیں',
                        style: TextStyle(fontSize: 18, color: Colors.black54)));
              }
              return ListView.builder(
                controller: sc,
                itemCount: docs.length,
                itemBuilder: (c, i) => PostCard(doc: docs[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class PostCard extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  const PostCard({super.key, required this.doc});

  String get uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> like(BuildContext context, bool liked) async {
    try {
      await doc.reference.update({
        'likes': liked
            ? FieldValue.arrayRemove([uid])
            : FieldValue.arrayUnion([uid]),
      });
    } catch (e) {
      if (context.mounted) showMsg(context, 'خرابی: $e');
    }
  }

  Future<void> remove(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('پوسٹ ہٹائیں؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('نہیں')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('ہاں، ہٹائیں')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await doc.reference.delete();
      } catch (e) {
        if (context.mounted) showMsg(context, 'خرابی: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = doc.data();
    final author = (d['authorId'] as String?) ?? '';
    final name = (d['authorName'] as String?) ?? '';
    final text = (d['text'] as String?) ?? '';
    final img = d['imageUrl'] as String?;
    final likes = ((d['likes'] as List?) ?? const []).cast<dynamic>();
    final liked = likes.contains(uid);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: UserAvatar(uid: author, name: name, radius: 21),
            title: Text(name,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
            subtitle: Text(_when(d['ts'] as Timestamp?),
                style: const TextStyle(fontSize: 12)),
            trailing: author == uid
                ? IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => remove(context),
                  )
                : null,
          ),
          if (text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: ValueListenableBuilder<double>(
                valueListenable: typeSize,
                builder: (c, sz, _) => Text(text, style: TextStyle(fontSize: sz)),
              ),
            ),
          if (img != null && img.isNotEmpty)
            NoInvert(child: Image.network(
              img,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (c, child, p) => p == null
                  ? child
                  : const SizedBox(
                      height: 180,
                      child: Center(child: CircularProgressIndicator())),
              errorBuilder: (c, e, s) => const SizedBox(
                  height: 80, child: Center(child: Text('تصویر نہیں کھلی'))),
            )),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => like(context, liked),
                  icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                      color: liked ? Colors.red : Colors.black54),
                  label: Text('${likes.length}',
                      style: const TextStyle(
                          fontSize: 16, color: Colors.black87)),
                ),
                TextButton.icon(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CommentsSheet(
                        postRef: doc.reference, isOwner: author == uid),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline,
                      color: Colors.black54),
                  label: Text('${(d['commentCount'] as num?)?.toInt() ?? 0}',
                      style: const TextStyle(
                          fontSize: 16, color: Colors.black87)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NewFeedPost extends StatefulWidget {
  final String name;
  const NewFeedPost({super.key, required this.name});

  @override
  State<NewFeedPost> createState() => _NewFeedPostState();
}

class _NewFeedPostState extends State<NewFeedPost> {
  final ctrl = TextEditingController();
  String? img;
  bool busy = false;

  Future<void> pick() async {
    setState(() => busy = true);
    try {
      final u = await pickAndUploadPhoto();
      if (u != null) img = u;
    } catch (e) {
      if (mounted) showMsg(context, 'خرابی: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> post() async {
    final t = ctrl.text.trim();
    if (t.isEmpty && img == null) {
      showMsg(context, 'کچھ لکھیں یا تصویر لگائیں');
      return;
    }
    setState(() => busy = true);
    try {
      final me = FirebaseAuth.instance.currentUser!;
      await FirebaseFirestore.instance.collection('feed').add({
        'authorId': me.uid,
        'authorName': widget.name,
        'text': t,
        'imageUrl': img,
        'likes': <String>[],
        'ts': FieldValue.serverTimestamp(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        showMsg(context, 'خرابی: $e');
        setState(() => busy = false);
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
        title: const Text('نئی پوسٹ'),
        actions: [
          TextButton(
            onPressed: busy ? null : post,
            child: const Text('پوسٹ کریں',
                style: TextStyle(color: Colors.white, fontSize: 18)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            controller: ctrl,
            minLines: 4,
            maxLines: 12,
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(
              hintText: 'کیا کہنا چاہتے ہیں؟',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
          if (img != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: NoInvert(child: Image.network(img!, height: 220, fit: BoxFit.cover)),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: busy ? null : pick,
            icon: const Icon(Icons.photo_library),
            label: Text(img == null ? 'تصویر چنیں' : 'دوسری تصویر چنیں',
                style: const TextStyle(fontSize: 18)),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
