import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final file = File('assets/images/1.jpg');
  if (!file.existsSync()) {
    print('1.jpg not found');
    return;
  }

  final bytes = file.readAsBytesSync();
  final image = img.decodeImage(bytes);
  if (image == null) {
    print('Failed to decode image');
    return;
  }

  print('Loaded 1.jpg with size: ${image.width}x${image.height}');

  // Save the full lockup
  File('assets/images/plaza_logo_full.jpg').writeAsBytesSync(bytes);

  // In 1.jpg, the 'P' mark is centered in upper half (approx top 10% to 58%, centered horizontally)
  // Let's crop a square region centered around the 'P' mark
  final cropSize = (image.height * 0.65).toInt();
  final cropX = ((image.width - cropSize) / 2).toInt();
  final cropY = (image.height * 0.10).toInt();

  final croppedP = img.copyCrop(
    image,
    x: cropX.clamp(0, image.width - 1),
    y: cropY.clamp(0, image.height - 1),
    width: cropSize.clamp(1, image.width),
    height: cropSize.clamp(1, image.height),
  );

  // Create high-res 1024x1024 master canvas
  final canvas1024 = img.Image(width: 1024, height: 1024);
  img.fill(canvas1024, color: img.ColorRgb8(12, 11, 10)); // #0C0B0A deep dark

  // Resize cropped 'P' to fit inside with comfortable 18% margin
  final targetMarkSize = (1024 * 0.70).toInt();
  final resizedP = img.copyResize(croppedP, width: targetMarkSize, height: targetMarkSize, interpolation: img.Interpolation.cubic);

  // Composite 'P' into center of canvas
  final destX = ((1024 - targetMarkSize) / 2).toInt();
  final destY = ((1024 - targetMarkSize) / 2).toInt();
  img.compositeImage(canvas1024, resizedP, dstX: destX, dstY: destY);

  // 1. Save master app icon
  final jpg1024 = img.encodeJpg(canvas1024, quality: 98);
  File('assets/images/app_icon.jpg').writeAsBytesSync(jpg1024);
  File('assets/images/plaza_icon.jpg').writeAsBytesSync(jpg1024);

  final png1024 = img.encodePng(canvas1024);
  File('assets/images/app_icon.png').writeAsBytesSync(png1024);

  // 2. Web Favicon (64x64)
  final favicon = img.copyResize(canvas1024, width: 64, height: 64, interpolation: img.Interpolation.cubic);
  File('web/favicon.png').writeAsBytesSync(img.encodePng(favicon));

  // 3. Web PWA Icons (192 & 512)
  final pwa192 = img.copyResize(canvas1024, width: 192, height: 192, interpolation: img.Interpolation.cubic);
  File('web/icons/Icon-192.png').writeAsBytesSync(img.encodePng(pwa192));
  File('web/icons/Icon-maskable-192.png').writeAsBytesSync(img.encodePng(pwa192));

  final pwa512 = img.copyResize(canvas1024, width: 512, height: 512, interpolation: img.Interpolation.cubic);
  File('web/icons/Icon-512.png').writeAsBytesSync(img.encodePng(pwa512));
  File('web/icons/Icon-maskable-512.png').writeAsBytesSync(img.encodePng(pwa512));

  // 4. Web HTML Splash images
  final splash1x = img.copyResize(canvas1024, width: 192, height: 192, interpolation: img.Interpolation.cubic);
  final splash2x = img.copyResize(canvas1024, width: 384, height: 384, interpolation: img.Interpolation.cubic);
  final splash3x = img.copyResize(canvas1024, width: 576, height: 576, interpolation: img.Interpolation.cubic);
  final splash4x = img.copyResize(canvas1024, width: 768, height: 768, interpolation: img.Interpolation.cubic);

  final splashBytes1x = img.encodePng(splash1x);
  final splashBytes2x = img.encodePng(splash2x);
  final splashBytes3x = img.encodePng(splash3x);
  final splashBytes4x = img.encodePng(splash4x);

  final splashDir = Directory('web/splash/img');
  if (splashDir.existsSync()) {
    File('web/splash/img/dark-1x.png').writeAsBytesSync(splashBytes1x);
    File('web/splash/img/dark-2x.png').writeAsBytesSync(splashBytes2x);
    File('web/splash/img/dark-3x.png').writeAsBytesSync(splashBytes3x);
    File('web/splash/img/dark-4x.png').writeAsBytesSync(splashBytes4x);
    File('web/splash/img/light-1x.png').writeAsBytesSync(splashBytes1x);
    File('web/splash/img/light-2x.png').writeAsBytesSync(splashBytes2x);
    File('web/splash/img/light-3x.png').writeAsBytesSync(splashBytes3x);
    File('web/splash/img/light-4x.png').writeAsBytesSync(splashBytes4x);
  }

  print('✅ Successfully generated all high-resolution brand icons and unified web splash assets!');
}
