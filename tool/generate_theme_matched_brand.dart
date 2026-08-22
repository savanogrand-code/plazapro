import 'dart:io';
import 'dart:math';
import 'package:image/image.dart' as img;

void main() {
  final bytes = File('assets/images/1.jpg').readAsBytesSync();
  final src = img.decodeImage(bytes)!;

  print('Processing 1.jpg with seamless color blending...');

  // Color constants matching Plaza Design System
  const bgR = 12, bgG = 11, bgB = 10; // #0C0B0A

  // Clean a cropped image by blending dark background pixels into pure #0C0B0A
  img.Image cleanDarkBackground(img.Image input, {int threshold = 38}) {
    final cleaned = img.Image.from(input);
    for (int y = 0; y < cleaned.height; y++) {
      for (int x = 0; x < cleaned.width; x++) {
        final p = cleaned.getPixel(x, y);
        final brightness = (p.r * 0.299 + p.g * 0.587 + p.b * 0.114).round();
        if (brightness <= threshold) {
          cleaned.setPixelRgb(x, y, bgR, bgG, bgB);
        } else if (brightness < threshold + 25) {
          // Smooth blend edge
          final factor = (brightness - threshold) / 25.0;
          final nr = (bgR * (1 - factor) + p.r * factor).round().clamp(0, 255);
          final ng = (bgG * (1 - factor) + p.g * factor).round().clamp(0, 255);
          final nb = (bgB * (1 - factor) + p.b * factor).round().clamp(0, 255);
          cleaned.setPixelRgb(x, y, nr, ng, nb);
        }
      }
    }
    return cleaned;
  }

  // ── 1. Pure Geometric 'P' Emblem for App Icon ──
  final rawEmblem = img.copyCrop(src, x: 490, y: 158, width: 204, height: 258);
  final cleanedEmblem = cleanDarkBackground(rawEmblem, threshold: 35);

  final canvasIcon = img.Image(width: 1024, height: 1024);
  img.fill(canvasIcon, color: img.ColorRgb8(bgR, bgG, bgB));

  final targetHeight = 580;
  final targetWidth = (204 * (targetHeight / 258)).toInt();
  final resizedEmblem = img.copyResize(cleanedEmblem, width: targetWidth, height: targetHeight, interpolation: img.Interpolation.cubic);

  final offsetX = ((1024 - targetWidth) / 2).toInt();
  final offsetY = ((1024 - targetHeight) / 2).toInt();
  img.compositeImage(canvasIcon, resizedEmblem, dstX: offsetX, dstY: offsetY);

  File('assets/images/app_icon.png').writeAsBytesSync(img.encodePng(canvasIcon));
  File('assets/images/app_icon.jpg').writeAsBytesSync(img.encodeJpg(canvasIcon, quality: 98));
  File('assets/images/plaza_icon.jpg').writeAsBytesSync(img.encodeJpg(canvasIcon, quality: 98));

  // ── 2. Web Favicon & PWA Icons ──
  final favicon = img.copyResize(canvasIcon, width: 64, height: 64, interpolation: img.Interpolation.cubic);
  File('web/favicon.png').writeAsBytesSync(img.encodePng(favicon));

  final pwa192 = img.copyResize(canvasIcon, width: 192, height: 192, interpolation: img.Interpolation.cubic);
  File('web/icons/Icon-192.png').writeAsBytesSync(img.encodePng(pwa192));
  File('web/icons/Icon-maskable-192.png').writeAsBytesSync(img.encodePng(pwa192));

  final pwa512 = img.copyResize(canvasIcon, width: 512, height: 512, interpolation: img.Interpolation.cubic);
  File('web/icons/Icon-512.png').writeAsBytesSync(img.encodePng(pwa512));
  File('web/icons/Icon-maskable-512.png').writeAsBytesSync(img.encodePng(pwa512));

  // ── 3. Full Brand Lockup ('P' Emblem + 'Plaza' Text) ──
  final rawLockup = img.copyCrop(src, x: 345, y: 145, width: 485, height: 460);
  final cleanedLockup = cleanDarkBackground(rawLockup, threshold: 35);

  final canvasLockup = img.Image(width: 1024, height: 1024);
  img.fill(canvasLockup, color: img.ColorRgb8(bgR, bgG, bgB));

  final lockupTargetW = 720;
  final lockupTargetH = (460 * (lockupTargetW / 485)).toInt();
  final resizedLockup = img.copyResize(cleanedLockup, width: lockupTargetW, height: lockupTargetH, interpolation: img.Interpolation.cubic);

  final lockupX = ((1024 - lockupTargetW) / 2).toInt();
  final lockupY = ((1024 - lockupTargetH) / 2).toInt();
  img.compositeImage(canvasLockup, resizedLockup, dstX: lockupX, dstY: lockupY);

  File('assets/images/plaza_logo_full.jpg').writeAsBytesSync(img.encodeJpg(canvasLockup, quality: 98));
  File('assets/images/plaza_lockup.png').writeAsBytesSync(img.encodePng(canvasLockup));

  // ── 4. Web HTML Splash Images ──
  final splash1x = img.copyResize(canvasLockup, width: 220, height: 220, interpolation: img.Interpolation.cubic);
  final splash2x = img.copyResize(canvasLockup, width: 440, height: 440, interpolation: img.Interpolation.cubic);
  final splash3x = img.copyResize(canvasLockup, width: 660, height: 660, interpolation: img.Interpolation.cubic);
  final splash4x = img.copyResize(canvasLockup, width: 880, height: 880, interpolation: img.Interpolation.cubic);

  final splashDir = Directory('web/splash/img');
  if (splashDir.existsSync()) {
    File('web/splash/img/dark-1x.png').writeAsBytesSync(img.encodePng(splash1x));
    File('web/splash/img/dark-2x.png').writeAsBytesSync(img.encodePng(splash2x));
    File('web/splash/img/dark-3x.png').writeAsBytesSync(img.encodePng(splash3x));
    File('web/splash/img/dark-4x.png').writeAsBytesSync(img.encodePng(splash4x));
    File('web/splash/img/light-1x.png').writeAsBytesSync(img.encodePng(splash1x));
    File('web/splash/img/light-2x.png').writeAsBytesSync(img.encodePng(splash2x));
    File('web/splash/img/light-3x.png').writeAsBytesSync(img.encodePng(splash3x));
    File('web/splash/img/light-4x.png').writeAsBytesSync(img.encodePng(splash4x));
  }

  print('✅ Seamless theme-matched brand generation complete!');
}
