import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final iconFile = File(r'C:\Users\HP\.gemini\antigravity-cli\brain\b81bed04-8400-4db9-943c-bbd25efd189d\plaza_vibrant_logo_1_1787360617992.jpg');
  final lockupFile = File(r'C:\Users\HP\.gemini\antigravity-cli\brain\b81bed04-8400-4db9-943c-bbd25efd189d\plaza_vibrant_lockup_2_1787360635494.jpg');

  if (!iconFile.existsSync() || !lockupFile.existsSync()) {
    print('Source images not found');
    return;
  }

  final iconBytes = iconFile.readAsBytesSync();
  final lockupBytes = lockupFile.readAsBytesSync();

  final iconImg = img.decodeImage(iconBytes)!;
  final lockupImg = img.decodeImage(lockupBytes)!;

  print('Decoded new brand assets: Icon (${iconImg.width}x${iconImg.height}), Lockup (${lockupImg.width}x${lockupImg.height})');

  // Master App Icons
  final icon1024 = img.copyResize(iconImg, width: 1024, height: 1024, interpolation: img.Interpolation.cubic);
  File('assets/images/app_icon.png').writeAsBytesSync(img.encodePng(icon1024));
  File('assets/images/app_icon.jpg').writeAsBytesSync(img.encodeJpg(icon1024, quality: 98));
  File('assets/images/plaza_icon.jpg').writeAsBytesSync(img.encodeJpg(icon1024, quality: 98));

  // Master Full Lockup
  final lockup1024 = img.copyResize(lockupImg, width: 1024, height: 1024, interpolation: img.Interpolation.cubic);
  File('assets/images/plaza_logo_full.jpg').writeAsBytesSync(img.encodeJpg(lockup1024, quality: 98));
  File('assets/images/plaza_lockup.png').writeAsBytesSync(img.encodePng(lockup1024));

  // Web Favicon (64x64)
  final favicon = img.copyResize(iconImg, width: 64, height: 64, interpolation: img.Interpolation.cubic);
  File('web/favicon.png').writeAsBytesSync(img.encodePng(favicon));

  // Web PWA Icons (192 & 512)
  final pwa192 = img.copyResize(iconImg, width: 192, height: 192, interpolation: img.Interpolation.cubic);
  File('web/icons/Icon-192.png').writeAsBytesSync(img.encodePng(pwa192));
  File('web/icons/Icon-maskable-192.png').writeAsBytesSync(img.encodePng(pwa192));

  final pwa512 = img.copyResize(iconImg, width: 512, height: 512, interpolation: img.Interpolation.cubic);
  File('web/icons/Icon-512.png').writeAsBytesSync(img.encodePng(pwa512));
  File('web/icons/Icon-maskable-512.png').writeAsBytesSync(img.encodePng(pwa512));

  // Web HTML Splash Images
  final splash1x = img.copyResize(lockupImg, width: 220, height: 220, interpolation: img.Interpolation.cubic);
  final splash2x = img.copyResize(lockupImg, width: 440, height: 440, interpolation: img.Interpolation.cubic);
  final splash3x = img.copyResize(lockupImg, width: 660, height: 660, interpolation: img.Interpolation.cubic);
  final splash4x = img.copyResize(lockupImg, width: 880, height: 880, interpolation: img.Interpolation.cubic);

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

  print('✅ Successfully installed vibrant 3D brand identity across all assets!');
}
