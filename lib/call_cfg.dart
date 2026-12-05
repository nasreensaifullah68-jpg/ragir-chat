import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

Map<String, dynamic> iceConfig() {
  const h = 'staticauth.openrelay.metered.ca';
  final user = '${DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400}';
  final cred = base64.encode(Hmac(sha1, utf8.encode('openrelayprojectsecret'))
      .convert(utf8.encode(user))
      .bytes);
  return {
    'iceServers': [
      {
        'urls': [
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
          'stun:$h:80',
        ]
      },
      {
        'urls': [
          'turn:$h:80',
          'turn:$h:80?transport=tcp',
          'turn:$h:443',
          'turns:$h:443?transport=tcp',
        ],
        'username': user,
        'credential': cred,
      },
    ],
    'sdpSemantics': 'unified-plan',
  };
}

String turnInfo = 'cfg?';
List<dynamic>? _turnCache;
DateTime _turnAt = DateTime(2000);

// Firestore کے config/turn میں url لکھا ہو تو وہاں سے اپنے TURN سرور لیتا ہے
Future<Map<String, dynamic>> iceConfigAsync() async {
  final base = iceConfig();
  try {
    if (_turnCache == null ||
        DateTime.now().difference(_turnAt).inMinutes > 20) {
      final d = await FirebaseFirestore.instance
          .collection('config')
          .doc('turn')
          .get();
      final url = (d.data()?['url'] as String?) ?? '';
      turnInfo = d.exists ? 'cfg1' : 'cfg0';
      final host = (d.data()?['host'] as String?) ?? '';
      final tu = (d.data()?['user'] as String?) ?? '';
      final tp = (d.data()?['pass'] as String?) ?? '';
      if (host.isNotEmpty && tu.isNotEmpty) {
        turnInfo = 'cfg1 h${host.length} u${tu.length} p${tp.length}';
        _turnCache = [
          {
            'urls': [
              'turn:$host:3478?transport=udp',
              'turn:$host:3478?transport=tcp',
              'turn:$host:80?transport=tcp',
              'turn:$host:443?transport=tcp',
              'turns:$host:443?transport=tcp',
            ],
            'username': tu,
            'credential': tp,
          }
        ];
        _turnAt = DateTime.now();
      } else if (url.isNotEmpty) {
        final r = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 8));
        final j = jsonDecode(r.body);
        if (j is List && j.isNotEmpty) {
          _turnCache = j;
          _turnAt = DateTime.now();
        }
      }
    }
    if (_turnCache != null) {
      final list = <dynamic>[
        {
          'urls': ['stun:stun.l.google.com:19302']
        },
        ..._turnCache!,
        // پچھلے مفت سرور بھی ساتھ رکھیں تاکہ ایک نہ چلے تو دوسرا چلے
        ...(base['iceServers'] as List<dynamic>).skip(1),
      ];
      return {'iceServers': list, 'sdpSemantics': 'unified-plan'};
    }
  } catch (e) {
    final m = e.toString();
    turnInfo = 'ERR ${m.length > 60 ? m.substring(0, 60) : m}';
  }
  return base;
}

String candType(String c) {
  if (c.contains(' typ relay')) return 'r';
  if (c.contains(' typ srflx')) return 's';
  return 'h';
}
