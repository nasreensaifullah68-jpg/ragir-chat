import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// Server link goes here later (full link ending with /api/notify).
// While this is empty, no push is sent and nothing else changes.
const pushUrl = 'https://ragir-chat-push-server.vercel.app/api/notify';

class PushService {
  static String? _uid;
  static String myName = '';

  // Asks for notification permission and saves this phone's token.
  static Future<void> init() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _uid == user.uid) return;
    _uid = user.uid;
    try {
      try {
        final d = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        myName = (d.data()?['name'] as String?) ?? '';
      } catch (_) {}
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      await _askBattery();
      final t = await m.getToken();
      if (t != null) await _save(user.uid, t);
      m.onTokenRefresh.listen((n) {
        final u = FirebaseAuth.instance.currentUser;
        if (u != null) _save(u.uid, n);
      });
    } catch (_) {}
  }

  // بیٹری آپٹمائزیشن بند کرنے کی اجازت (Allow دبانے سے خود ہو جاتی ہے)
  static Future<void> _askBattery() async {
    try {
      const ch = MethodChannel('ragir/battery');
      final ok = await ch.invokeMethod<bool>('isIgnoring') ?? true;
      if (ok) return;
      final sp = await SharedPreferences.getInstance();
      final n = sp.getInt('battAsk') ?? 0;
      if (n >= 3) return;
      await sp.setInt('battAsk', n + 1);
      await ch.invokeMethod('request');
    } catch (_) {}
  }

  static Future<void> _save(String uid, String token) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .set({'fcm': token}, SetOptions(merge: true));
  }

  // گروپ کے باقی ممبروں کو نوٹیفکیشن (سرور ممبر خود چیک کرتا ہے)
  static Future<void> notifyGroup(
      String groupId, String groupName, String body) async {
    if (pushUrl.isEmpty) return;
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) return;
      await http
          .post(
            Uri.parse(pushUrl),
            headers: {
              'content-type': 'application/json',
              'authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'groupId': groupId,
              'kind': 'msg',
              'title': groupName,
              'body': body,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  // Tells the server to send a push to another person.
  static Future<void> notify(
      String toUid, String kind, String title, String body) async {
    if (pushUrl.isEmpty) return;
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) return;
      await http
          .post(
            Uri.parse(pushUrl),
            headers: {
              'content-type': 'application/json',
              'authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'toUid': toUid,
              'kind': kind,
              'title': (kind == 'msg' && myName.isNotEmpty) ? myName : title,
              'body': body,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }
}
