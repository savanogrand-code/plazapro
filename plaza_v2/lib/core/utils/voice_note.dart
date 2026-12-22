import '../config/env.dart';

/// Cloudinary hosts files for everyone, so the account has to be ours.
bool isOurCloudinary(Uri uri) => uri.scheme == 'https' && uri.host == 'res.cloudinary.com' && uri.pathSegments.firstOrNull == Env.cloudinaryCloudName;

/// Voice notes are ordinary messages that read `[AUDIO:<link>]`.
class VoiceNote {
  const VoiceNote._({this.path, this.url});

  /// Path in the private `chat-media` bucket. It needs a short-lived link to play.
  final String? path;

  /// A link that plays as it is.
  final String? url;

  bool get playable => path != null || url != null;

  /// Null when the message isn't a voice note.
  /// Only Plaza's own storage is ever opened, so a message can't make someone's phone load a stranger's link.
  static VoiceNote? parse(String content) {
    if (!content.startsWith('[AUDIO:') || !content.endsWith(']')) return null;
    final link = content.substring(7, content.length - 1), uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'https') return const VoiceNote._();
    final path = privateChatPath(link);
    if (path != null) return VoiceNote._(path: path);
    if (isOurCloudinary(uri)) return VoiceNote._(url: uri.toString());
    return const VoiceNote._();
  }
}

/// Where a file sits in the private `chat-media` bucket, or null if the link is to somewhere else.
/// Old messages name the previous server, but the files were moved, so only the path matters.
String? privateChatPath(String link) {
  final parts = Uri.tryParse(link)?.pathSegments ?? const <String>[], i = parts.indexOf('chat-media');
  return i >= 0 && i + 1 < parts.length ? parts.sublist(i + 1).join('/') : null;
}

String clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
