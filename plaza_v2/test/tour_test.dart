import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:plaza/core/photos/photos.dart';
import 'package:plaza/core/video/tour.dart';
import 'package:plaza/main.dart' show tryAgain;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

const cdn = 'https://res.cloudinary.com/drjomxmbv/video/upload/';
XFile clip([String name = 'walk.mp4', int size = 10]) => XFile.fromData(Uint8List(size), name: name, path: name, length: size, mimeType: name.endsWith('mp4') ? 'video/mp4' : null);

void main() {
  test('only videos kept by Plaza are played', () {
    expect(isOurVideo('${cdn}v1/housing_tours/a.mov'), isTrue);
    for (final bad in [null, '', 'https://evil.test/a.mp4', 'https://res.cloudinary.com/other/video/upload/a.mp4', '${cdn}a.mp4?x=1', '$cdn../a.mp4', 'javascript:alert(1)']) {
      expect(isOurVideo(bad), isFalse, reason: '$bad');
    }
  });

  test('a small MP4 and a picture are made from any format', () {
    expect(lightTour('${cdn}v1/housing_tours/a.mov'), '${cdn}f_mp4,vc_h264,q_auto,c_limit,w_720,h_1280/v1/housing_tours/a.mp4');
    expect(tourPoster('${cdn}v1/housing_tours/a.mov'), '${cdn}so_1,f_jpg,q_auto,c_limit,w_640/v1/housing_tours/a.jpg');
    expect(lightTour('https://api.plazapro.shop/storage/v1/object/public/listing-videos/a.mp4'), isNull);
  });

  test('a file that is not a video, or is empty, is refused in plain words', () async {
    final t = TourVideo(null);
    await expectLater(t.choose(clip('letter.pdf')), throwsA(isA<PhotoProblem>()));
    await expectLater(t.choose(clip('walk.mp4', 0)), throwsA(isA<PhotoProblem>()));
    expect(t.isEmpty, isTrue);
  });

  test('a failed upload keeps the video, and trying again sends it once', () async {
    final t = TourVideo(null);
    await t.choose(clip());
    await expectLater(t.upload((_, _) => throw Exception('offline')), throwsA(isA<PhotoProblem>()));
    expect((t.isEmpty, t.progress), (false, null));
    var sent = 0;
    Future<String> send(XFile f, void Function(double) p) async {
      sent++;
      p(.5);
      expect(t.progress, .5);
      return '${cdn}new.mp4';
    }

    expect(await t.upload(send), '${cdn}new.mp4');
    expect(await t.upload(send), '${cdn}new.mp4');
    expect(sent, 1);
  });

  test('removing it clears the link', () async {
    final t = TourVideo('${cdn}old.mp4')..remove();
    expect(await t.upload((_, _) async => 'no'), isNull);
  });

  test('a bad connection is tried again for a few seconds only, and a refusal never', () {
    var all = Duration.zero;
    for (var n = 0; tryAgain(n, TimeoutException('')) != null; n++) {
      all += tryAgain(n, TimeoutException(''))!;
    }
    expect(all, lessThan(const Duration(seconds: 4)));
    expect(tryAgain(0, PlatformException(code: 'x')), isNotNull);
    expect(tryAgain(0, const PostgrestException(message: 'no')), isNull);
  });
}
