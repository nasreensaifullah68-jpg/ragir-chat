import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'channels.dart';
import 'chat.dart';
import 'chat_list.dart';
import 'darkpref.dart';
import 'contact.dart';
import 'easy_home.dart';
import 'uiscale.dart';
import 'feed.dart';
import 'admin.dart';
import 'group.dart';
import 'invite.dart';
import 'main.dart';
import 'pages.dart';
import 'people.dart';
import 'qr_page.dart';
import 'me.dart';
import 'settings.dart';
import 'status.dart';
import 'update.dart';
import 'ui.dart';

class HomeScreen extends StatefulWidget {
  final String name;
  const HomeScreen({super.key, required this.name});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  Timer? timer;
  int tab = 0;
  int filter = 0;
  bool searching = false;
  bool isAdminUser = false;
  final search = TextEditingController();
  final searchFocus = FocusNode();

  String get q => search.text.trim().toLowerCase();
  bool get isEmail => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(q);

  Future<void> setOnline(bool on) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(u.uid).set({
        'online': on,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 40), (_) => setOnline(true));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    setOnline(true);
    startTimer();
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) promptUpdateIfNew(context);
    });
    checkAdmin().then((v) {
      if (mounted && v) setState(() => isAdminUser = true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setOnline(true);
      startTimer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      timer?.cancel();
      setOnline(false);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    searchFocus.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  List<PersonDoc> results = [];

  bool get canFind => q.length >= 3;

  Future<void> findPerson() async {
    if (!canFind) {
      showMsg(context, 'کم از کم 3 حرف لکھیں');
      return;
    }
    setState(() => searching = true);
    try {
      final r = await searchPeople(q);
      if (!mounted) return;
      final myId = FirebaseAuth.instance.currentUser!.uid;
      final list = r.where((d) => d.id != myId).toList();
      setState(() => results = list);
      if (list.isEmpty) showMsg(context, 'کوئی نہیں ملا');
    } catch (e) {
      if (mounted) showMsg(context, 'خرابی: $e');
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Future<void> openPerson(PersonDoc d) async {
    try {
      await openChatWith(context, widget.name, d);
    } catch (e) {
      if (mounted) showMsg(context, 'خرابی: $e');
    }
    if (!mounted) return;
    search.clear();
    setState(() => results = []);
  }

  void openContact() {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ContactScreen(onFind: (t) {
              search.text = t;
              findPerson();
            })));
  }

  void openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  Future<void> logout() async {
    await setOnline(false);
    await FirebaseAuth.instance.signOut();
  }

  Widget searchBox() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: TextField(
        controller: search,
        focusNode: searchFocus,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {
          if (!canFind) results = [];
        }),
        onSubmitted: (_) {
          if (canFind) findPerson();
        },
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          hintText: 'نام، جی میل یا نمبر سے تلاش کریں',
          filled: true,
          fillColor: softBg,
          prefixIcon: const Icon(Icons.search, color: green, size: 28),
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    search.clear();
                    setState(() => results = []);
                  },
                ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide.none),
        ),
      ),
    );
  }

  Widget chatsTab(String myId) {
    final isNumber = isEmail;
    final showFind = canFind;
    return Column(
      children: [
        searchBox(),
        Container(
          color: Colors.white,
          child: PillTabs(
            labels: const ['تمام چیٹس', 'گروپ', 'ذاتی', 'پسندیدہ'],
            selected: filter,
            onTap: (i) => setState(() => filter = i),
          ),
        ),
        if (showFind)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: searching ? null : findPerson,
                icon: searching
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 3, color: Colors.white))
                    : const Icon(Icons.chat),
                label: const Text('تلاش کریں',
                    style: TextStyle(fontSize: 17)),
              ),
            ),
          ),
        if (results.isNotEmpty)
          PeopleResults(docs: results, onTap: openPerson),
        Expanded(
          child: filter == 1
              ? GroupList(
                  myId: myId,
                  myName: widget.name,
                  query: isNumber ? '' : search.text.trim())
              : ChatList(
                  myId: myId,
                  query: isNumber ? '' : search.text.trim(),
                  filter: filter,
                ),
        ),
      ],
    );
  }

  PreferredSizeWidget chatsBar() {
    return AppBar(
      toolbarHeight: 60,
      backgroundColor: green,
      foregroundColor: Colors.white,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.search, size: 26),
        onPressed: () => searchFocus.requestFocus(),
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BrandLogo(size: 40),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('راہگیر چیٹ',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
              Text('Rahgeer Chat', style: TextStyle(fontSize: 13)),
            ],
          ),
        ],
      ),
      actions: [
        Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu, size: 28),
            onPressed: () => Scaffold.of(ctx).openEndDrawer(),
          ),
        ),
      ],
    );
  }

  Widget drawerItem(IconData icon, String text, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: green, size: 28),
      title: Text(text, style: const TextStyle(fontSize: 20)),
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
    );
  }

  Widget drawer() {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: green,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const BrandLogo(size: 72),
                  const SizedBox(height: 10),
                  Text(widget.name,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ],
              ),
            ),
            drawerItem(Icons.person, 'میری پروفائل', () => setState(() => tab = 3)),
            drawerItem(Icons.person_add_alt_1, 'نیا رابطہ', openContact),
            drawerItem(Icons.group_add, 'نیا گروپ بنائیں', () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => CreateGroupPage(myName: widget.name)));
            }),
            drawerItem(Icons.campaign, 'نیا چینل بنائیں', () => setState(() => tab = 1)),
            drawerItem(Icons.qr_code_scanner, 'میرا QR / اسکین کریں', () {
              Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => QrPage(myName: widget.name)));
            }),
            if (isAdminUser)
              drawerItem(Icons.admin_panel_settings, 'ایڈمن', () {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminPage()));
              }),
            drawerItem(Icons.format_size, 'ایپ کا سائز', () {
              Navigator.of(context).pop();
              pickUiScale(context);
            }),
            drawerItem(Icons.accessibility_new, 'آسان موڈ (بڑے بٹن)', () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EasyHome()));
            }),
            drawerItem(Icons.share, 'دوستوں کو بلائیں', () => inviteFriends(context)),
            drawerItem(Icons.system_update, 'ایپ اپڈیٹ', () {
              Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const UpdatePage()));
            }),
            drawerItem(Icons.settings, 'سیٹنگز', openSettings),
            drawerItem(Icons.dark_mode, darkMode.value ? 'لائٹ موڈ' : 'ڈارک موڈ', () {
              Navigator.of(context).pop();
              setDark(!darkMode.value);
            }),
            drawerItem(Icons.info, 'ایپ کے بارے میں', () {
              Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AboutPage()));
            }),
            const Divider(),
            drawerItem(Icons.logout, 'لاگ آؤٹ', logout),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myId = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Scaffold(
      backgroundColor: softBg,
      endDrawer: drawer(),
      appBar: tab == 0
          ? chatsBar()
          : (tab == 3
              ? AppBar(
                  title: const Text('میرا پروفائل',
                      style:
                          TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                )
              : null),
      floatingActionButton: tab == 0
          ? FloatingActionButton.small(
              backgroundColor: green,
              foregroundColor: Colors.white,
              tooltip: 'نئی چیٹ',
              onPressed: openContact,
              child: const Icon(Icons.edit),
            )
          : null,
      body: tab == 0
          ? chatsTab(myId)
          : (tab == 1
              ? ChannelsScreen(name: widget.name)
              : tab == 2
                  ? StatusScreen(name: widget.name)
                  : tab == 4
                      ? FeedScreen(name: widget.name)
                      : MeTab(name: widget.name, onLogout: logout)),
      bottomNavigationBar: NavigationBar(
        height: 64,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFD6F5E5),
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(
              icon: ValueListenableBuilder<int>(
                  valueListenable: unreadTotal,
                  builder: (_, n, __) => Badge(
                      isLabelVisible: n > 0,
                      label: Text(n > 99 ? '99' : '$n'),
                      child: const Icon(Icons.chat_bubble_outline))),
              selectedIcon: const Icon(Icons.chat_bubble, color: green),
              label: 'چیٹس'),
          const NavigationDestination(
              icon: Icon(Icons.campaign_outlined),
              selectedIcon: Icon(Icons.campaign, color: green),
              label: 'چینلز'),
          const NavigationDestination(
              icon: Icon(Icons.circle_outlined),
              selectedIcon: Icon(Icons.circle, color: green),
              label: 'اسٹیٹس'),
          const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: green),
              label: 'میں'),
          const NavigationDestination(
              icon: Icon(Icons.dynamic_feed_outlined),
              selectedIcon: Icon(Icons.dynamic_feed, color: green),
              label: 'میڈیا'),
        ],
      ),
    );
  }
}
