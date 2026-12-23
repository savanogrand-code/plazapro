import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// The phone decodes the picture (so HEIC works and it comes out upright), then it's saved as a plain JPEG.
Future<Uint8List?> toJpeg(Uint8List bytes, int maxSide) async {
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) => w <= maxSide && h <= maxSide
          ? const ui.TargetImageSize()
          : w >= h
          ? ui.TargetImageSize(width: maxSide)
          : ui.TargetImageSize(height: maxSide),
    );
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    final (w, h) = (image.width, image.height);
    image.dispose();
    codec.dispose();
    if (data == null) return null;
    return await compute(_encode, (data.buffer.asUint8List(), w, h));
  } catch (_) {
    return null;
  }
}

Uint8List _encode((Uint8List, int, int) p) {
  final (rgba, w, h) = p;
  final rgb = Uint8List(w * h * 3);
  for (var i = 0, o = 0; i < rgba.length; i += 4) {
    final a = rgba[i + 3], white = 255 - a; // see-through parts become white
    rgb[o++] = (rgba[i] * a) ~/ 255 + white;
    rgb[o++] = (rgba[i + 1] * a) ~/ 255 + white;
    rgb[o++] = (rgba[i + 2] * a) ~/ 255 + white;
  }
  return img.encodeJpg(img.Image.fromBytes(width: w, height: h, bytes: rgb.buffer), quality: 82);
}
