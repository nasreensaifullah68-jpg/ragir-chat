import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'attach.dart';
import 'avatar.dart';
import 'chat_bubble.dart';
import 'emoji_pad.dart';
import 'call.dart';
import 'camera.dart';
import 'fontpref.dart';
import 'main.dart';
import 'media.dart';
import 'chat_search.dart';
import 'photo.dart';
import 'push.dart';
import 'report.dart';
import 'media_page.dart';
import 'react.dart';
import 'stars.dart';
import 'wallpaper.dart';
import 'ui.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherName;
  const ChatScreen({super.key, required this.chatId, required this.otherName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final controller = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!;
  Timer? tick;
  String? markedId;
  bool uploading = false;
  bool recording = false;
  bool hasText = false;
  Map<String, dynamic>? replyTo;
  Timestamp? _tpAt;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  DateTime _typedAt = DateTime(2000);

  bool get otherTyping =>
      _tpAt != null && DateTime.now().difference(_tpAt!.toDate()).inSeconds.abs() < 8;

  String _preview(Map<String, dynamic> m) {
    final t = (m['text'] as String?) ?? '';
    if (t.isNotEmpty) return t.length > 80 ? '${t.substring(0, 80)}...' : t;
    if (m['imageUrl'] != null) return '📷 فوٹو';
    if (m['audioUrl'] != null) return '🎤 آواز';
    return 'پیغام';
  }

  // جواب کے ساتھ بھیجنے والا ڈیٹا
  Map<String, dynamic> _wr(Map<String, dynamic> d) {
    final r = replyTo;
    if (r != null) {
      replyTo = null;
      return {...d, 'reply': r};
    }
    return d;
  }

  DocumentReference<Map<String, dynamic>> get chatRef =>
      FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

  String get otherId =>
      widget.chatId.split('_').firstWhere((x) => x != me.uid,
          orElse: () => me.uid);

  void _sz() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    loadTypeSize();
    typeSize.addListener(_sz);
    loadWallpaper();
    chatBg.addListener(_sz);
    _sub = chatRef.snapshots().listen((s) {
      final tp = (s.data()?['typing'] as Map?)?[otherId];
      final ts = tp is Timestamp ? tp : null;
      if (ts?.millisecondsSinceEpoch != _tpAt?.millisecondsSinceEpoch &&
          mounted) {
        setState(() => _tpAt = ts);
      }
    }, onError: (_) {});
    controller.addListener(() {
      final h = controller.text.trim().isNotEmpty;
      if (h != hasText && mounted) setState(() => hasText = h);
      if (h && DateTime.now().difference(_typedAt).inSeconds >= 3) {
        _typedAt = DateTime.now();
        chatRef
            .update({'typing.${me.uid}': FieldValue.serverTimestamp()})
            .catchError((_) {});
      }
    });
    tick = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    typeSize.removeListener(_sz);
    chatBg.removeListener(_sz);
    _sub?.cancel();
    tick?.cancel();
    controller.dispose();
    super.dispose();
  }

  Future<void> markRead() async {
    try {
      await chatRef.update({
        'lastRead.${me.uid}': FieldValue.serverTimestamp(),
        'unread.${me.uid}': 0,
      });
    } catch (_) {}
  }

  Future<void> run(Future<void> Function() job) async {
    if (uploading) return;
    setState(() => uploading = true);
    try {
      await job();
    } catch (e) {
      if (mounted) showMsg(context, 'خرابی: $e');
    }
    if (mounted) setState(() => uploading = false);
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    controller.clear();
    try {
      await postMsg(chatRef, me.uid, _wr({'text': text}), text);
      PushService.notify(otherId, 'msg', 'نیا پیغام', text);
    } catch (e) {
      if (mounted) showMsg(context, 'خرابی: $e');
    }
  }

  Future<void> sendPhoto(ImageSource source) async {
    if (uploading) return;
    final mode = await choosePhotoMode(context);
    if (mode == null) return;
    await run(() async {
      final url = await pickAndUploadFrom(source);
      if (url != null) {
        await postMsg(chatRef, me.uid,
            _wr({'imageUrl': url, 'photoMode': mode}), '📷 فوٹو');
        PushService.notify(otherId, 'msg', 'نیا پیغام', '📷 فوٹو');
      }
    });
  }

  Future<void> sendVoice(String path, int secs) async {
    setState(() => recording = false);
    await run(() async {
      final url = await uploadAudio(path);
      if (url != null) {
        await postMsg(chatRef, me.uid,
            _wr({'audioUrl': url, 'audioSecs': secs}), '🎤 آواز');
        PushService.notify(otherId, 'msg', 'نیا پیغام', '🎤 آواز');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: chatBg.value,
      appBar: AppBar(
        title: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(otherId)
              .snapshots(),
          builder: (context, s) {
            final status =
                otherTyping ? 'ٹائپ کر رہا ہے...' : lastSeenText(s.data?.data());
            return Row(
              children: [
                UserAvatar(uid: otherId, name: widget.otherName, radius: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.otherName,
                          style: const TextStyle(fontSize: 20)),
                      if (status.isNotEmpty)
                        Text(status, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        backgroundColor: green,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'ویڈیو کال',
            icon: const Icon(Icons.videocam, size: 24),
            onPressed: () => CallService.instance
                .startCall(otherId, widget.otherName, video: true),
          ),
          IconButton(
            tooltip: 'کال کریں',
            icon: const Icon(Icons.call, size: 22),
            onPressed: () =>
                CallService.instance.startCall(otherId, widget.otherName),
          ),
          IconButton(
            tooltip: 'مزید',
            icon: const Icon(Icons.more_vert),
            onPressed: () => showModalBottomSheet(
              context: context,
              builder: (_) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.text_fields, color: green),
                      title: const Text('لکھائی کا سائز',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        pickTypeSize(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.photo_library, color: green),
                      title: const Text('فوٹو اور آوازیں',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => MediaPage(chatId: widget.chatId)));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.star, color: green),
                      title: const Text('تارا لگے پیغام',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const StarsPage()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.palette, color: green),
                      title: const Text('چیٹ کا رنگ',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        pickWallpaper(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.search, color: green),
                      title: const Text('پیغاموں میں تلاش',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) =>
                                ChatSearchPage(chatId: widget.chatId)));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.call, color: green),
                      title: const Text('آواز کی کال',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        CallService.instance
                            .startCall(otherId, widget.otherName);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.videocam, color: green),
                      title: const Text('ویڈیو کال',
                          style: TextStyle(fontSize: 19)),
                      onTap: () {
                        Navigator.pop(context);
                        CallService.instance.startCall(
                            otherId, widget.otherName,
                            video: true);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: chatRef.snapshots(),
              builder: (context, chatSnap) {
                final lr =
                    chatSnap.data?.data()?['lastRead'] as Map<String, dynamic>?;
                final otherRead = lr?[otherId] as Timestamp?;
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: chatRef
                      .collection('messages')
                      .orderBy('createdAt', descending: true)
                      .limit(200)
                      .snapshots(),
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text('خرابی: ${snap.error}'),
                          ),
                        ),
                      );
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snap.data!.docs;
                    if (docs.isNotEmpty) {
                      final newest = docs.first;
                      if (newest.data()['senderId'] != me.uid &&
                          newest.id != markedId) {
                        markedId = newest.id;
                        WidgetsBinding.instance
                            .addPostFrameCallback((_) => markRead());
                      }
                    }
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final m = docs[i].data();
                        final mine = m['senderId'] == me.uid;
                        final ts = m['createdAt'] as Timestamp?;
                        final read = ts != null &&
                            otherRead != null &&
                            otherRead.millisecondsSinceEpoch >=
                                ts.millisecondsSinceEpoch;
                        return GestureDetector(
                          onHorizontalDragEnd: (d) {
                            if ((d.primaryVelocity ?? 0).abs() > 350) {
                              setState(() => replyTo = {
                                    'text': _preview(m),
                                    'name': mine ? 'آپ' : widget.otherName
                                  });
                            }
                          },
                          onLongPress: () => showReactSheet(context,
                              onStar: ((m['text'] as String?) ?? '').isEmpty
                                  ? null
                                  : () {
                                      addStar(
                                          mine ? 'آپ' : widget.otherName,
                                          m['text'] as String);
                                      showMsg(context, 'تارا لگ گیا');
                                    },
                              ref: docs[i].reference,
                              mine: mine,
                              onReport: mine
                                  ? null
                                  : () => reportChatMsg(context,
                                      chatId: widget.chatId,
                                      accusedId: otherId,
                                      accusedName: widget.otherName,
                                      msgId: docs[i].id,
                                      m: m),
                              text: m['text'] as String?,
                              current: (m['reactions']
                                  as Map<String, dynamic>?)?[me.uid] as String?),
                          child: Align(
                          alignment: mine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: MsgBubble(
                              m: m,
                              mine: mine,
                              read: read,
                              ref: docs[i].reference),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          if (replyTo != null)
            Container(
              width: double.infinity,
              color: const Color(0xFFE8F5E9),
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Row(children: [
                const Icon(Icons.reply, color: green, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${replyTo!['name']}',
                            style: const TextStyle(
                                color: green,
                                fontWeight: FontWeight.bold,
                                fontSize: 13)),
                        Text('${replyTo!['text']}',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                ),
                IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => setState(() => replyTo = null)),
              ]),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: recording
                  ? RecorderBar(
                      onSend: sendVoice,
                      onCancel: () => setState(() => recording = false))
                  : Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: const [
                                BoxShadow(
                                    color: Color(0x1A000000),
                                    blurRadius: 4,
                                    offset: Offset(0, 1)),
                              ],
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: () =>
                                      showEmojiPad(context, controller),
                                  icon: const Icon(Icons.emoji_emotions_outlined,
                                      color: Colors.black45, size: 23),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: controller,
                                    minLines: hasText ? 2 : 1,
                                    maxLines: 4,
                                    style: TextStyle(fontSize: typeSize.value),
                                    decoration: const InputDecoration(
                                      hintText: 'پیغام لکھیں',
                                      border: InputBorder.none,
                                      contentPadding:
                                          EdgeInsets.symmetric(vertical: 12),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: uploading
                                      ? null
                                      : () => run(() => sendAttachment(
                                          context, chatRef, me.uid)),
                                  icon: const Icon(Icons.attach_file,
                                      color: green, size: 23),
                                ),
                                IconButton(
                                  onPressed: uploading
                                      ? null
                                      : () => sendPhoto(ImageSource.gallery),
                                  icon: uploading
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 3))
                                      : const Icon(Icons.photo,
                                          color: green, size: 23),
                                ),
                                IconButton(
                                  onPressed: uploading
                                      ? null
                                      : () => sendPhoto(ImageSource.camera),
                                  icon: const Icon(Icons.photo_camera,
                                      color: green, size: 23),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleAvatar(
                          radius: 27,
                          backgroundColor: green,
                          child: IconButton(
                            color: Colors.white,
                            onPressed: hasText
                                ? send
                                : (uploading
                                    ? null
                                    : () => setState(() => recording = true)),
                            icon: Icon(hasText ? Icons.send : Icons.mic,
                                size: 28),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
