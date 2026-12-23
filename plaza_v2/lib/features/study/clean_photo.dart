import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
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
    final (w, h) = (photo.width, photo.height);
    final pixels = (await photo.toByteData())!;
    photo.dispose();
    codec.dispose();
    return await compute(_jpeg, (pixels.buffer.asUint8List(), w, h)); // off the main thread, so the screen doesn't freeze
  } catch (_) {
    return bytes;
  }
}

Uint8List _jpeg((Uint8List, int, int) p) => img.encodeJpg(img.Image.fromBytes(width: p.$2, height: p.$3, bytes: p.$1.buffer, numChannels: 4), quality: 88);
