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
    final uri = Uri.tryParse(content.substring(7, content.length - 1));
    if (uri == null || uri.scheme != 'https') return const VoiceNote._();
    // Old messages name the previous server, but the files were moved, so only the path matters
    final parts = uri.pathSegments, i = parts.indexOf('chat-media');
    if (i >= 0 && i + 1 < parts.length) return VoiceNote._(path: parts.sublist(i + 1).join('/'));
    if (uri.host == 'res.cloudinary.com') return VoiceNote._(url: uri.toString());
    return const VoiceNote._();
  }
}

/// One-line text for chat lists and notifications, which may cut a message short.
String messagePreview(String content) => content.startsWith('[AUDIO:') ? '🎤 Voice note' : content;

String clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
