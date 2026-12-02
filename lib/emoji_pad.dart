import 'package:flutter/material.dart';

const _emojis = [
  '😀', '😃', '😄', '😁', '😆', '😅', '😂', '🤣', '😊', '😇',
  '🙂', '😉', '😍', '🥰', '😘', '😋', '😎', '🤩', '🥳', '😏',
  '😢', '😭', '😤', '😡', '😱', '😨', '🤔', '🤗', '😴', '🤒',
  '👍', '👎', '👏', '🙌', '🙏', '🤝', '💪', '👋', '✌️', '👌',
  '❤️', '💚', '💙', '💛', '🧡', '💜', '🖤', '💔', '💯', '🔥',
  '⭐', '✨', '🎉', '🎁', '🎂', '🌹', '🌙', '☀️', '🌈', '☕',
  '🕌', '📿', '🤲', '🕋', '🌴', '🏠', '🚗', '✈️', '📱', '💬',
];

// ایموجی کی پٹی کھولتا ہے؛ دبانے سے ایموجی لکھائی میں جُڑ جاتا ہے
void showEmojiPad(BuildContext context, TextEditingController c) {
  showModalBottomSheet(
    context: context,
    builder: (_) => SafeArea(
      child: SizedBox(
        height: 280,
        child: GridView.count(
          crossAxisCount: 8,
          padding: const EdgeInsets.all(8),
          children: [
            for (final e in _emojis)
              InkWell(
                onTap: () {
                  final t = c.text;
                  final s = c.selection;
                  final i = (s.isValid && s.start >= 0) ? s.start : t.length;
                  final j = (s.isValid && s.end >= 0) ? s.end : t.length;
                  c.value = TextEditingValue(
                    text: t.replaceRange(i, j, e),
                    selection: TextSelection.collapsed(offset: i + e.length),
                  );
                },
                child: Center(
                    child: Text(e, style: const TextStyle(fontSize: 26))),
              ),
          ],
        ),
      ),
    ),
  );
}
