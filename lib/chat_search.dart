import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';

// چیٹ کے آخری 500 پیغاموں میں لفظ ڈھونڈنا
class ChatSearchPage extends StatefulWidget {
  final String chatId;
  const ChatSearchPage({super.key, required this.chatId});

  @override
  State<ChatSearchPage> createState() => _ChatSearchPageState();
}

class _ChatSearchPageState extends State<ChatSearchPage> {
  List<Map<String, dynamic>> all = [];
  bool loading = true;
  String q = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final s = await FirebaseFirestore.instance
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(500)
          .get();
      all = s.docs.map((d) => d.data()).toList();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  String when(Timestamp? t) {
    if (t == null) return '';
    final l = t.toDate().toLocal();
    return '${l.day}/${l.month}  ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final key = q.trim().toLowerCase();
    final res = key.isEmpty
        ? <Map<String, dynamic>>[]
        : all
            .where((m) =>
                ((m['text'] as String?) ?? '').toLowerCase().contains(key))
            .toList();
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
        backgroundColor: green,
        foregroundColor: Colors.white,
        title: TextField(
          autofocus: true,
          style: const TextStyle(color: Colors.white, fontSize: 19),
          cursorColor: Colors.white,
          decoration: const InputDecoration(
              hintText: 'پیغاموں میں لفظ ڈھونڈیں',
              hintStyle: TextStyle(color: Colors.white70),
              border: InputBorder.none),
          onChanged: (v) => setState(() => q = v),
        ),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : key.isEmpty
              ? const Center(child: Text('اوپر لفظ لکھیں'))
              : res.isEmpty
                  ? const Center(child: Text('کوئی پیغام نہیں ملا'))
                  : ListView.separated(
                      itemCount: res.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) => ListTile(
                        tileColor: Colors.white,
                        title: Text('${res[i]['text']}',
                            style: const TextStyle(fontSize: 18)),
                        subtitle: Text(when(res[i]['createdAt'] as Timestamp?)),
                      ),
                    ),
    );
  }
}
