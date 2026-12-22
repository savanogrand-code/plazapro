import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/chat/widgets/audio_bubble.dart';

void main() {
  test('finds a voice note in the private bucket, whichever server the link names', () {
    expect(chatMediaPath('https://old.example/storage/v1/object/public/chat-media/audio_17.m4a'), 'audio_17.m4a');
    expect(chatMediaPath('https://api.plazapro.shop/storage/v1/object/public/chat-media/abc/audio_17.webm?x=1'), 'abc/audio_17.webm');
    expect(chatMediaPath('https://res.cloudinary.com/x/video/upload/a.m4a'), null);
  });
}
