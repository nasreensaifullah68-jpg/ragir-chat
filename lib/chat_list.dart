import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'avatar.dart';
import 'chat.dart';
import 'main.dart';
import 'ui.dart';

// کل نئے پیغام اور کتنے لوگوں کے (چیٹس والے ٹیب کے بیج کے لیے)
final ValueNotifier<int> unreadTotal = ValueNotifier<int>(0);

class _Row {
  final String id;
  final String otherId;
  final String otherName;
  final Map<String, dynamic> d;
  _Row(this.id, this.otherId, this.otherName, this.d);
}

class ChatList extends StatefulWidget {
  final String myId;
  final String query;
  final int filter;
  const ChatList({
    super.key,
    required this.myId,
    required this.query,
    required this.filter,
  });

  @override
  State<ChatList> createState() => _ChatListState();
}

class _ChatListState extends State<ChatList> {
  Set<String> favs = {};
  Map<String, int> hid = {};

  @override
  void initState() {
    super.initState();
    loadFavs();
  }

  Future<void> loadFavs() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      final h = <String, int>{};
      for (final e in (p.getStringList('hid') ?? [])) {
        final i = e.lastIndexOf('|');
        if (i > 0) h[e.substring(0, i)] = int.tryParse(e.substring(i + 1)) ?? 0;
      }
      setState(() {
        favs = (p.getStringList('fav') ?? []).toSet();
        hid = h;
      });
    } catch (_) {}
  }

  Future<void> toggleFav(String id) async {
    final on = !favs.contains(id);
    setState(() => on ? favs.add(id) : favs.remove(id));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(on ? 'پسندیدہ میں شامل' : 'پسندیدہ سے ہٹا دیا'),
        duration: const Duration(seconds: 2)));
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('fav', favs.toList());
    } catch (_) {}
  }

  // چیٹ لسٹ سے ہٹانا (نیا پیغام آنے پر دوبارہ دکھے گی)
  Future<void> hideChat(String id, Timestamp? upd) async {
    final ms = upd?.millisecondsSinceEpoch ?? 0;
    setState(() => hid[id] = ms);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(
          'hid', hid.entries.map((e) => '${e.key}|${e.value}').toList());
    } catch (_) {}
  }

  void chatMenu(_Row r, Timestamp? upd) {
    showModalBottomSheet(
      context: context,
      builder: (sheet) => SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.star, color: gold),
              title: Text(favs.contains(r.id)
                  ? 'پسندیدہ سے ہٹائیں'
                  : 'پسندیدہ میں ڈالیں'),
              onTap: () {
                Navigator.pop(sheet);
                toggleFav(r.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.visibility_off),
              title: const Text('چیٹ لسٹ سے ہٹائیں'),
              subtitle: const Text('نیا پیغام آنے پر دوبارہ دکھے گی'),
              onTap: () {
                Navigator.pop(sheet);
                hideChat(r.id, upd);
              },
            ),
          ]),
        ),
      ),
    );
  }

  String timeText(Timestamp? ts) {
    if (ts == null) return '';
    final l = ts.toDate().toLocal();
    final now = DateTime.now();
    final same = l.year == now.year && l.month == now.month && l.day == now.day;
    if (same) {
      final h = l.hour.toString().padLeft(2, '0');
      final m = l.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    return '${l.day}/${l.month}';
  }

  Widget note(String t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, color: Colors.black54)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.filter == 1) return note('گروپ چیٹ جلد آ رہی ہے');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: widget.myId)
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
        final rows = <_Row>[];
        for (final doc in snap.data!.docs) {
          final d = doc.data();
          final names = Map<String, dynamic>.from(d['names'] ?? {});
          final ids = List<String>.from(d['participants'] ?? []);
          final otherId = ids.firstWhere((x) => x != widget.myId, orElse: () => widget.myId);
          final otherName = (names[otherId] as String?) ?? 'نامعلوم';
          if (widget.query.isNotEmpty && !otherName.contains(widget.query)) continue;
          final hms = hid[doc.id];
          final ums = (d['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
          if (hms != null && ums <= hms) continue;
          rows.add(_Row(doc.id, otherId, otherName, d));
        }
        if (widget.filter == 3) rows.removeWhere((r) => !favs.contains(r.id));
        rows.sort((a, b) {
          final fa = favs.contains(a.id) ? 1 : 0;
          final fb = favs.contains(b.id) ? 1 : 0;
          if (fa != fb) return fb - fa;
          final ta = a.d['updatedAt'] as Timestamp?;
          final tb = b.d['updatedAt'] as Timestamp?;
          return (tb?.millisecondsSinceEpoch ?? 0)
              .compareTo(ta?.millisecondsSinceEpoch ?? 0);
        });
        int total = 0;
        int people = 0;
        final counts = <String, int>{};
        for (final r in rows) {
          counts[r.id] = _unreadOf(r);
          if (counts[r.id]! > 0) {
            total += counts[r.id]!;
            people++;
          }
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (unreadTotal.value != total) unreadTotal.value = total;
        });
        if (rows.isEmpty) {
          if (widget.filter == 3) {
            return note('کوئی پسندیدہ چیٹ نہیں۔\nکسی چیٹ کو دیر تک دبا کر ⭐ لگائیں');
          }
          return note(widget.query.isNotEmpty
              ? 'اس نام کی کوئی چیٹ نہیں ملی'
              : 'ابھی کوئی چیٹ نہیں۔\nاوپر کسی کا جی میل لکھ کر تلاش کریں');
        }
        final list = ListView.separated(
          padding: const EdgeInsets.only(bottom: 90),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, indent: 76),
          itemBuilder: (context, i) {
            final r = rows[i];
            final last = (r.d['lastMessage'] as String?) ?? 'پیغام لکھیں';
            final lastSender = r.d['lastSenderId'] as String?;
            final upd = r.d['updatedAt'] as Timestamp?;
            final lr = r.d['lastRead'] as Map<String, dynamic>?;
            final myRead = lr?[widget.myId] as Timestamp?;
            final cnt = counts[r.id] ?? 0;
            final unread = lastSender != null &&
                lastSender != widget.myId &&
                upd != null &&
                (myRead == null ||
                    myRead.millisecondsSinceEpoch < upd.millisecondsSinceEpoch);
            return ListTile(
              tileColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              leading: UserAvatar(uid: r.otherId, name: r.otherName, radius: 24),
              title: Row(
                children: [
                  Flexible(
                    child: Text(r.otherName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold)),
                  ),
                  if (favs.contains(r.id))
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(Icons.star, color: gold, size: 20),
                    ),
                ],
              ),
              onLongPress: () => chatMenu(r, upd),
              subtitle: Text(last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      color: unread ? Colors.black : Colors.black54,
                      fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(timeText(upd),
                      style: TextStyle(
                          fontSize: 12,
                          color: unread ? green : Colors.black45)),
                  const SizedBox(height: 6),
                  cnt > 0
                      ? Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: green,
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(cnt > 99 ? '99' : '$cnt',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        )
                      : const SizedBox(height: 20),
                ],
              ),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ChatScreen(chatId: r.id, otherName: r.otherName))),
            );
          },
        );
        if (total == 0) return list;
        return Column(children: [
          Container(
            width: double.infinity,
            color: const Color(0xFFD6F5E5),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(
                '$people لوگوں کے ${total > 99 ? 99 : total} نئے پیغام',
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: green)),
          ),
          Expanded(child: list),
        ]);
      },
    );
  }

  // نئے پیغام گننا: نیا کاؤنٹر، ورنہ پرانا طریقہ (کم از کم 1)
  int _unreadOf(_Row r) {
    final u = r.d['unread'];
    if (u is Map && u[widget.myId] is num) {
      final n = (u[widget.myId] as num).toInt();
      if (n > 0) return n;
    }
    final lastSender = r.d['lastSenderId'] as String?;
    final upd = r.d['updatedAt'] as Timestamp?;
    final lr = r.d['lastRead'] as Map<String, dynamic>?;
    final myRead = lr?[widget.myId] as Timestamp?;
    final old = lastSender != null &&
        lastSender != widget.myId &&
        upd != null &&
        (myRead == null ||
            myRead.millisecondsSinceEpoch < upd.millisecondsSinceEpoch);
    return old ? 1 : 0;
  }
}
