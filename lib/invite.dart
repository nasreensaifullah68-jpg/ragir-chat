import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart';

const _apkLink =
    'https://github.com/nasreensaifullah68-jpg/ragir-chat/releases/latest/download/Rahgeer-Chat.apk';

String get inviteText =>
    'راہگیر چیٹ: مفت اردو چیٹ ایپ۔ یہاں سے ڈاؤن لوڈ کریں:\n$_apkLink';

// دوستوں کو ایپ کا لنک بھیجنا (واٹس ایپ یا کاپی)
void inviteFriends(BuildContext context) {
  showModalBottomSheet(
    context: context,
    builder: (sheet) => SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text('دوستوں کو بلائیں',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.chat, color: green),
            title: const Text('واٹس ایپ پر بھیجیں'),
            onTap: () async {
              Navigator.pop(sheet);
              try {
                final ok = await launchUrl(
                    Uri.parse(
                        'https://wa.me/?text=${Uri.encodeComponent(inviteText)}'),
                    mode: LaunchMode.externalApplication);
                if (!ok && context.mounted) {
                  showMsg(context, 'واٹس ایپ نہیں کھل سکا، لنک کاپی کریں');
                }
              } catch (_) {
                if (context.mounted) {
                  showMsg(context, 'واٹس ایپ نہیں کھل سکا، لنک کاپی کریں');
                }
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy, color: green),
            title: const Text('لنک کاپی کریں'),
            onTap: () async {
              Navigator.pop(sheet);
              await Clipboard.setData(ClipboardData(text: inviteText));
              if (context.mounted) showMsg(context, 'لنک کاپی ہو گیا');
            },
          ),
        ]),
      ),
    ),
  );
}
