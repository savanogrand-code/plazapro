import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// The browser opens the picture (upright) and saves a plain JPEG. Null when it can't open that kind of file.
Future<Uint8List?> toJpeg(Uint8List bytes, int maxSide) async {
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS));
  try {
    final image = web.HTMLImageElement()..src = url;
    await image.decode().toDart;
    final (w, h) = (image.naturalWidth, image.naturalHeight);
    if (w == 0 || h == 0) return null;
    final scale = math.min(1.0, maxSide / math.max(w, h));
    final canvas = web.HTMLCanvasElement()
      ..width = (w * scale).round()
      ..height = (h * scale).round();
    final c = canvas.getContext('2d') as web.CanvasRenderingContext2D
      ..imageSmoothingQuality = 'high'
      ..fillStyle = '#ffffff'.toJS;
    c.fillRect(0, 0, canvas.width, canvas.height); // see-through parts become white
    c.drawImage(image, 0, 0, canvas.width, canvas.height);
    final done = Completer<web.Blob?>();
    canvas.toBlob(((web.Blob? b) => done.complete(b)).toJS, 'image/jpeg', .82.toJS);
    final blob = await done.future;
    canvas
      ..width = 0
      ..height = 0; // iPhones keep little memory for canvases
    return blob == null ? null : (await blob.arrayBuffer().toDart).toDart.asUint8List();
  } catch (_) {
    return null;
  } finally {
    web.URL.revokeObjectURL(url);
  }
}
