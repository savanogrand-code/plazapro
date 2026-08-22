import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final bytes = File('assets/images/1.jpg').readAsBytesSync();
  final image = img.decodeImage(bytes)!;

  print('Image dimensions: ${image.width}x${image.height}');

  // Find bounding box of the top emblem (Y < 430)
  int minX = image.width, maxX = 0;
  int minY = image.height, maxY = 0;

  for (int y = 50; y < 440; y++) {
    for (int x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      // Brightness threshold (since background is near black)
      final r = pixel.r;
      final g = pixel.g;
      final b = pixel.b;
      if (r > 40 || g > 40 || b > 40) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }

  print('Emblem bounding box: X=[$minX, $maxX] (width=${maxX - minX}), Y=[$minY, $maxY] (height=${maxY - minY})');

  // Find bounding box of text 'Plaza' (Y > 440)
  int tMinX = image.width, tMaxX = 0;
  int tMinY = image.height, tMaxY = 0;

  for (int y = 440; y < image.height; y++) {
    for (int x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      final r = pixel.r;
      final g = pixel.g;
      final b = pixel.b;
      if (r > 50 || g > 50 || b > 50) {
        if (x < tMinX) tMinX = x;
        if (x > tMaxX) tMaxX = x;
        if (y < tMinY) tMinY = y;
        if (y > tMaxY) tMaxY = y;
      }
    }
  }

  print('Text bounding box: X=[$tMinX, $tMaxX] (width=${tMaxX - tMinX}), Y=[$tMinY, $tMaxY] (height=${tMaxY - tMinY})');
}
