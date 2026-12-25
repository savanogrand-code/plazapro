import 'package:flutter/services.dart';

/// 150000 → "150,000". Kobo from a pasted "150,000.00" is dropped, not read as extra zeros.
String groupThousands(String digits) => digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
int nairaValue(String text) => int.tryParse(text.split('.').first.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

class NairaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    var d = now.text.split('.').first.replaceAll(RegExp(r'[^0-9]'), '').replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (d.length > 9) return old;
    final after = RegExp(r'\d').allMatches(now.text.split('.').first.substring(now.selection.end.clamp(0, now.text.split('.').first.length))).length;
    final text = groupThousands(d);
    var at = text.length, left = after;
    while (left > 0 && at > 0) {
      if (text[--at] != ',') left--;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: at));
  }
}
