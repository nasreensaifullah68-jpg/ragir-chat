import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'darkpref.dart';
import 'main.dart';
import 'media.dart';

// اس چیٹ کی ساری فوٹو اور آوازیں ایک جگہ (آخری 300 پیغاموں میں سے)
class MediaPage extends StatefulWidget {
  final String chatId;
  const MediaPage({super.key, required this.chatId});

  @override
  State<MediaPage> createState() => _MediaPageState();
}

class _MediaPageState extends State<MediaPage> {
  List<String> photos = [];
  List<Map<String, dynamic>> voices = [];
  bool loading = true;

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
          .limit(300)
          .get();
      for (final d in s.docs) {
        final m = d.data();
        if ((m['imageUrl'] as String?) != null) photos.add(m['imageUrl']);
        if ((m['audioUrl'] as String?) != null) voices.add(m);
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  void open(String url) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => NoInvert(
              child: Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white),
                body: Center(
                    child: InteractiveViewer(child: Image.network(url))),
              ),
            )));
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
          title: const Text('فوٹو اور آوازیں'),
          bottom: TabBar(
              indicatorColor: Colors.white,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              tabs: [
                Tab(text: 'فوٹو (${photos.length})'),
                Tab(text: 'آوازیں (${voices.length})'),
              ]),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [
                photos.isEmpty
                    ? const Center(child: Text('کوئی فوٹو نہیں'))
                    : GridView.builder(
                        padding: const EdgeInsets.all(6),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 4,
                                crossAxisSpacing: 4),
                        itemCount: photos.length,
                        itemBuilder: (_, i) => GestureDetector(
                          onTap: () => open(photos[i]),
                          child: NoInvert(
                            child: Image.network(photos[i],
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                    Icons.broken_image,
                                    color: Colors.black26)),
                          ),
                        ),
                      ),
                voices.isEmpty
                    ? const Center(child: Text('کوئی آواز نہیں'))
                    : ListView(padding: const EdgeInsets.all(10), children: [
                        for (final m in voices)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: VoiceBubble(
                                  url: m['audioUrl'] as String,
                                  secs: ((m['audioSecs'] as num?) ?? 0)
                                      .toInt()),
                            ),
                          ),
                      ]),
              ]),
      ),
    );
  }
}
