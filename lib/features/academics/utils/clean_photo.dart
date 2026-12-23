import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

/// Makes a phone photo upright, at most 2200 px, and a plain JPEG without location details.
/// The server needs this to cut drawings out. Gives the photo back unchanged if it can't be opened.
Future<Uint8List> cleanPhoto(Uint8List bytes) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (w, h) {
      final k = min(1.0, 2200 / max(w, h));
      return ui.TargetImageSize(width: (w * k).round(), height: (h * k).round());
    });
    final photo = (await codec.getNextFrame()).image;
    final pixels = (await photo.toByteData())!;
    final out = img.encodeJpg(img.Image.fromBytes(width: photo.width, height: photo.height, bytes: pixels.buffer, numChannels: 4), quality: 88);
    photo.dispose();
    codec.dispose();
    return out;
  } catch (_) {
    return bytes;
  }
}
