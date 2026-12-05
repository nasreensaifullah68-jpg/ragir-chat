import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'camera.dart';
import 'fontpref.dart';
import 'group_info.dart';
import 'main.dart';

// گالی وغیرہ کی سادہ پہچان (اصل فیصلہ ایڈمن کرتا ہے)
const _badWords = [
  'fuck', 'bitch', 'bastard', 'harami', 'haramzada', 'kutta', 'kamina',
  'chutiya', 'madarchod', 'behenchod', 'randi', 'bhosdi', 'gandu',
  'حرامی', 'حرامزادہ', 'کتا', 'کمینہ', 'کنجر', 'رنڈی', 'بھڑوا', 'مادرچود',
  'हरामी', 'कुत्ता', 'कमीना', 'रंडी', 'चूतिया', 'मादरचोद',
];

bool looksBad(String t) {
  final l = t.toLowerCase();
  return _badWords.any(l.contains);
}

// گروپ کی چیٹ (لکھے ہوئے پیغام + رپورٹ + معلومات)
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
      if (!mounted) return;
      final s = e.toString();
      showMsg(
          context,
          s.contains('permission-denied')
              ? 'پیغام نہیں گیا: آپ گروپ میں نہیں ہیں یا آپ پر پابندی ہے'
              : 'پیغام نہیں گیا');
    }
  }

  bool sending = false;

  Future<void> sendPhoto(ImageSource src) async {
    if (sending) return;
    setState(() => sending = true);
    try {
      final url = await pickAndUploadFrom(src);
      if (url != null) {
        await ref.collection('messages').add({
          'text': '',
          'imageUrl': url,
          'senderId': me.uid,
          'senderName': widget.myName,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await ref.update({
          'lastMessage': '${widget.myName}: 📷 فوٹو',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (_) {
      if (mounted) showMsg(context, 'فوٹو نہیں گئی');
    }
    if (mounted) setState(() => sending = false);
  }

  void photoMenu() {
    showModalBottomSheet(
      context: context,
      builder: (sheet) => SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: green),
              title: const Text('گیلری سے فوٹو'),
              onTap: () {
                Navigator.pop(sheet);
                sendPhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera, color: green),
              title: const Text('کیمرے سے فوٹو'),
              onTap: () {
                Navigator.pop(sheet);
                sendPhoto(ImageSource.camera);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> report(String msgId, Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('رپورٹ کریں؟'),
        content: const Text('یہ پیغام ایڈمن کو بھیجا جائے گا۔'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('نہیں')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('رپورٹ')),
        ],
      ),
    );
    if (ok != true) return;
    final text = (m['text'] as String?) ?? '';
    try {
      await FirebaseFirestore.instance.collection('reports').add({
        'reporter': me.uid,
        'reporterName': widget.myName,
        'accused': m['senderId'],
        'accusedName': m['senderName'] ?? '',
        'text': text,
        'groupId': widget.groupId,
        'groupName': widget.name,
        'msgId': msgId,
        'flag': looksBad(text),
        'status': 'open',
        'at': FieldValue.serverTimestamp(),
      });
      if (mounted) showMsg(context, 'رپورٹ ایڈمن کو بھیج دی گئی');
    } catch (_) {
      if (mounted) showMsg(context, 'رپورٹ نہیں جا سکی');
    }
  }

  void msgMenu(String id, Map<String, dynamic> m) {
    final mine = m['senderId'] == me.uid;
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!mine)
              ListTile(
                leading: const Icon(Icons.flag, color: Colors.red),
                title: const Text('رپورٹ کریں'),
                onTap: () {
                  Navigator.pop(context);
                  report(id, m);
                },
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete),
                title: const Text('پیغام حذف کریں'),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    await ref.collection('messages').doc(id).delete();
                  } catch (_) {}
                },
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: softBg,
      appBar: AppBar(
        backgroundColor: green,
        foregroundColor: Colors.white,
        title: Text(widget.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'font') pickTypeSize(context);
              if (v == 'info') {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => GroupInfoPage(
                        groupId: widget.groupId, myName: widget.myName)));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'info', child: Text('گروپ کی معلومات')),
              PopupMenuItem(value: 'font', child: Text('لکھائی کا سائز')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ref
                .collection('messages')
                .orderBy('createdAt', descending: true)
                .limit(200)
                .snapshots(),
            builder: (context, snap) {
              if (snap.hasError) {
                return const Center(child: Text('آپ اس گروپ میں نہیں ہیں'));
              }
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
                      child: GestureDetector(
                        onLongPress: () => msgMenu(docs[i].id, m),
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.78),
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
                                if ((m['imageUrl'] as String?) != null)
                                  GestureDetector(
                                    onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                            builder: (_) => Scaffold(
                                                  backgroundColor: Colors.black,
                                                  appBar: AppBar(
                                                      backgroundColor:
                                                          Colors.black,
                                                      foregroundColor:
                                                          Colors.white),
                                                  body: Center(
                                                      child: InteractiveViewer(
                                                          child: Image.network(
                                                              m['imageUrl']
                                                                  as String))),
                                                ))),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                          m['imageUrl'] as String,
                                          width: 220,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Text('فوٹو نہیں کھل سکی')),
                                    ),
                                  ),
                                if (((m['text'] as String?) ?? '').isNotEmpty)
                                  Text((m['text'] as String?) ?? '',
                                      style: TextStyle(fontSize: sz)),
                              ]),
                        ),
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
              IconButton(
                  onPressed: sending ? null : photoMenu,
                  icon: Icon(sending ? Icons.hourglass_top : Icons.photo,
                      color: green)),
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
                    icon: const Icon(Icons.send,
                        color: Colors.white, size: 20)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
