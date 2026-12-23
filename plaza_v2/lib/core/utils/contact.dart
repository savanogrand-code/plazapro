import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// "0803 123 4567" → "2348031234567", the way WhatsApp links need it. Null when it can't be a phone number.
String? intlNumber(String? raw) {
  var d = (raw ?? '').replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('2340')) d = '234${d.substring(4)}';
  if (d.length == 11 && d.startsWith('0')) d = '234${d.substring(1)}';
  if (d.length == 10 && RegExp('^[789]').hasMatch(d)) d = '234$d';
  if (d.startsWith('0') || d.length < 11 || d.length > 15) return null;
  return RegExp(r'^2348?0+$').hasMatch(d) ? null : d; // the old app's made-up number
}

String? checkPhone(String? v) => intlNumber(v) == null ? 'Enter a full phone number' : null;

Future<void> _open(BuildContext context, Uri uri, String problem) async {
  final say = ScaffoldMessenger.of(context);
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  say.showSnackBar(SnackBar(content: Text(problem)));
}

/// [number] comes from [intlNumber].
Future<void> openWhatsApp(BuildContext context, String number, String text) =>
    _open(context, Uri.https('wa.me', '/$number', {'text': text}), "Couldn't open WhatsApp. Is it installed?");

Future<void> callNumber(BuildContext context, String number) => _open(context, Uri(scheme: 'tel', path: '+$number'), "Couldn't open the phone app.");
