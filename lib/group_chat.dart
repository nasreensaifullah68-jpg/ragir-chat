import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'camera.dart';
import 'fontpref.dart';
import 'group_info.dart';
import 'main.dart';
import 'media.dart';
import 'push.dart';
import 'report.dart';
import 'darkpref.dart';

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
      notifyGroup('${widget.myName}: $t');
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
  bool recording = false;
  List<String> adminIds = [];

  @override
  void initState() {
    super.initState();
    ref.get().then((s) {
      if (!mounted) return;
      setState(() => adminIds = List<String>.from(s.data()?['admins'] ?? []));
    }).catchError((_) {});
  }

  void notifyGroup(String body) {
    PushService.notifyGroup(widget.groupId, widget.name, body);
  }

  Future<void> sendVoice(String path, int secs) async {
    setState(() {
      recording = false;
      sending = true;
    });
    try {
      final url = await uploadAudio(path);
      if (url != null) {
        await ref.collection('messages').add({
          'text': '',
          'audioUrl': url,
          'audioSecs': secs,
          'senderId': me.uid,
          'senderName': widget.myName,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await ref.update({
          'lastMessage': '${widget.myName}: 🎤 آواز',
          'updatedAt': FieldValue.serverTimestamp(),
        });
        notifyGroup('${widget.myName}: 🎤 آواز');
      }
    } catch (_) {
      if (mounted) showMsg(context, 'آواز نہیں گئی');
    }
    if (mounted) setState(() => sending = false);
  }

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
        notifyGroup('${widget.myName}: 📷 فوٹو');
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

  // رپورٹ صرف اسی گروپ کے ایڈمن کو جاتی ہے
  Future<void> report(String msgId, Map<String, dynamic> m) async {
    final why = await askReason(context);
    if (why == null) return;
    final text = (m['text'] as String?) ?? '';
    try {
      await ref.collection('reports').add({
        'reporter': me.uid,
        'reporterName': widget.myName,
        'accused': m['senderId'],
        'accusedName': m['senderName'] ?? '',
        'text': text,
        'imageUrl': m['imageUrl'],
        'audioUrl': m['audioUrl'],
        'reason': why,
        'msgId': msgId,
        'flag': looksBad(text),
        'status': 'open',
        'at': FieldValue.serverTimestamp(),
      });
      if (mounted) showMsg(context, 'رپورٹ گروپ کے ایڈمن کو بھیج دی گئی');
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
            if (mine || adminIds.contains(me.uid))
              ListTile(
                leading: const Icon(Icons.delete),
                title: Text(mine ? 'پیغام حذف کریں' : 'پیغام حذف کریں (ایڈمن)'),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    await ref.collection('messages').doc(id).delete();
                  } catch (_) {
                    if (mounted) showMsg(context, 'حذف نہیں ہو سکا');
                  }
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
                                            builder: (_) => NoInvert(child: Scaffold(
                                                  backgroundColor: Colors.black,
                                                  appBar: AppBar(
                                                      backgroundColor:
                                                          Colors.black,
                                                      foregroundColor:
                                                          Colors.white),
                                                  body: Center(
                                                      child: InteractiveViewer(
                                                          child: NoInvert(child: Image.network(
                                                              m['imageUrl']
                                                                  as String)))),
                                                )))),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: NoInvert(child: Image.network(
                                          m['imageUrl'] as String,
                                          width: 220,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Text('فوٹو نہیں کھل سکی'))),
                                    ),
                                  ),
                                if ((m['audioUrl'] as String?) != null)
                                  VoiceBubble(
                                      url: m['audioUrl'] as String,
                                      secs: ((m['audioSecs'] as num?) ?? 0)
                                          .toInt()),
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
            child: recording
                ? RecorderBar(
                    onSend: sendVoice,
                    onCancel: () => setState(() => recording = false))
                : Row(children: [
              IconButton(
                  onPressed: sending ? null : photoMenu,
                  icon: Icon(sending ? Icons.hourglass_top : Icons.photo,
                      color: green)),
              IconButton(
                  onPressed:
                      sending ? null : () => setState(() => recording = true),
                  icon: const Icon(Icons.mic, color: green)),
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
