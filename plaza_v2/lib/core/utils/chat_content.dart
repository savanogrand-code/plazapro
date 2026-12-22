import '../config/env.dart';
import '../data/models/models.dart';
import 'format.dart';
import 'voice_note.dart';

/// What a chat message holds. The Android app writes some kinds in brackets, such as `[OFFER:15000]`.
sealed class ChatContent {
  const ChatContent();

  factory ChatContent.of(Message m) {
    if (m.mediaUrl?.isNotEmpty ?? false) return ChatPicture.of(m.mediaUrl!);
    final text = m.content;
    final voice = VoiceNote.parse(text);
    if (voice != null) return ChatVoice(voice);
    if (text.startsWith(_flag)) return ChatText(text.substring(_flag.length), careful: true);
    final parts = RegExp(r'^\[(OFFER|MEETUP|MEDIA|INQUIRY):(.+)\]$', dotAll: true).firstMatch(text);
    if (parts == null) return ChatText(text);
    final body = parts[2]!.trim();
    switch (parts[1]) {
      case 'OFFER':
        final amount = _amount(body.replaceAll(RegExp(r'[₦,\s]'), ''));
        return amount == null ? ChatText('Offer: $body') : ChatOffer(naira(amount));
      case 'MEETUP':
        return ChatMeetUp(body);
      case 'MEDIA':
        return ChatPicture.of(body);
      default:
        return ChatEnquiry._parse(body) ?? ChatText(text);
    }
  }
}

/// Messages are typed by people, so only a sensible whole amount counts as one.
int? _amount(String s) {
  final n = RegExp(r'^\d{1,10}(\.0+)?$').hasMatch(s) ? num.parse(s).toInt() : 0;
  return n > 0 && n <= 1000000000 ? n : null;
}

/// The Android app marks messages that mention bank transfers.
const _flag = '[SAFETY_FLAG] ';

class ChatText extends ChatContent {
  const ChatText(this.text, {this.careful = false});
  final String text;
  final bool careful;
}

class ChatVoice extends ChatContent {
  const ChatVoice(this.note);
  final VoiceNote note;
}

class ChatOffer extends ChatContent {
  const ChatOffer(this.amount);
  final String amount;
}

class ChatMeetUp extends ChatContent {
  const ChatMeetUp(this.place);
  final String place;
}

class ChatPicture extends ChatContent {
  const ChatPicture._({this.path, this.url});
  factory ChatPicture.of(String link) {
    final path = privateChatPath(link);
    return path != null ? ChatPicture._(path: path) : ChatPicture._(url: safePhoto(link));
  }

  /// Path in the private `chat-media` bucket, or a link that opens as it is. Neither: it can't be shown.
  final String? path, url;
}

/// The listing someone asked about, as it was when they asked.
class ChatEnquiry extends ChatContent {
  const ChatEnquiry._({required this.housing, required this.id, required this.title, this.price, this.photo});
  final bool housing;
  final String id, title;
  final String? price, photo;

  String get route => '/${housing ? 'housing' : 'market'}/$id';

  /// kind|id|title|₦price|photo. A title may itself contain "|".
  static ChatEnquiry? _parse(String body) {
    final p = body.split('|');
    if (p.length < 5 || !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(p[1])) return null;
    final m = RegExp(r'^₦([\d.]+)(?:/(\w+))?$').firstMatch(p[p.length - 2]);
    final amount = m == null ? null : _amount(m[1]!);
    return ChatEnquiry._(
      housing: p[0] == 'housing',
      id: p[1],
      title: p.sublist(2, p.length - 2).join('|'),
      price: amount == null ? null : '${naira(amount)}${m![2] == null ? '' : ' ${rentPeriodLabel(m[2]!)}'}',
      photo: safePhoto(p.last),
    );
  }
}

/// A picture link, if it's in Plaza's own storage: our server or our Cloudinary account.
/// Pictures load by themselves, so any other link could be used to see who opened a chat.
String? safePhoto(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null || uri.scheme != 'https') return null;
  const public = '/storage/v1/object/public/';
  // Old messages name the previous server; the files were moved here
  if (uri.path.startsWith(public) && (uri.host.endsWith('.supabase.co') || uri.host == Uri.parse(Env.supabaseUrl).host)) {
    return '${Env.supabaseUrl}${uri.path}';
  }
  return isOurCloudinary(uri) ? uri.toString() : null;
}

/// One line for chat lists and notifications, which may cut a message short.
String messagePreview(String content) {
  if (content.startsWith(_flag)) return content.substring(_flag.length);
  const names = {
    '[AUDIO:': 'Voice note',
    '[MEDIA:': 'Picture',
    '[OFFER:': 'Offer',
    '[MEETUP:': 'Meet-up spot',
    '[INQUIRY:': 'Asked about a listing',
  };
  for (final e in names.entries) {
    if (content.startsWith(e.key)) return e.value;
  }
  return content;
}
