import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/utils/chat_content.dart';
import 'package:plaza/core/utils/voice_note.dart';

void main() {
  test('finds our own recordings, whichever server the link names', () {
    expect(VoiceNote.parse('[AUDIO:https://old.supabase.co/storage/v1/object/public/chat-media/audio_17.m4a]')!.path, 'audio_17.m4a');
    expect(VoiceNote.parse('[AUDIO:https://api.plazapro.shop/storage/v1/object/public/chat-media/abc/audio_17.webm?x=1]')!.path, 'abc/audio_17.webm');
    expect(VoiceNote.parse('[AUDIO:https://res.cloudinary.com/drjomxmbv/video/upload/a.m4a]')!.url, 'https://res.cloudinary.com/drjomxmbv/video/upload/a.m4a');
  });
  test("never opens anyone else's link, and labels notes without a recording", () {
    for (final x in ['https://evil.example/a.mp3', 'https://res.cloudinary.com/someone/video/upload/a.m4a', 'http://res.cloudinary.com/a.m4a', 'https://res.cloudinary.com.evil.example/a', 'javascript:alert(1)', '0:14', '']) {
      expect(VoiceNote.parse('[AUDIO:$x]')!.playable, false, reason: x);
    }
  });
  test('ordinary messages are left alone', () {
    expect(VoiceNote.parse('Is [AUDIO:x] working?'), null);
    expect(messagePreview('Good evening'), 'Good evening');
    expect(messagePreview('[AUDIO:https://api.plazapro.shop/storage/v1/obj'), 'Voice note');
  });
  test('times', () => expect([clock(const Duration(seconds: 7)), clock(const Duration(seconds: 75))], ['0:07', '1:15']));
}
