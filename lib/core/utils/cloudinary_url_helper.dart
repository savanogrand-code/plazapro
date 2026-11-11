/// Helper to build optimized, secure Cloudinary delivery URLs with transformations.
class CloudinaryUrl {
  static const String cloudName = 'drjomxmbv';

  /// Validates whether a given URL string is usable as a remote image.
  static bool isValid(String? url) {
    if (url == null) return false;
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    if (!trimmed.startsWith('http://') &&
        !trimmed.startsWith('https://') &&
        !trimmed.startsWith('blob:')) {
      return false;
    }
    // Block broken legacy test URLs that fail to resolve or trigger certificate errors
    if (trimmed.contains('via.placeholder.com') ||
        trimmed.contains('placeholder.jpg') ||
        trimmed == 'null' ||
        trimmed == 'undefined') {
      return false;
    }
    return true;
  }

  /// Normalizes URL to HTTPS to prevent Web mixed-content blocking.
  static String normalize(String url) {
    final trimmed = url.trim();
    if (trimmed.startsWith('http://') && !trimmed.startsWith('http://localhost')) {
      return 'https://${trimmed.substring(7)}';
    }
    return trimmed;
  }

  /// Takes a raw Cloudinary URL and returns an optimized version with f_auto, q_auto, and width.
  /// If [ecoMode] is true, uses q_auto:eco and compresses image weight by ~70%.
  static String optimized(String url, {int width = 450, bool ecoMode = false}) {
    final normalized = normalize(url);
    if (!normalized.contains('cloudinary.com')) return normalized;

    // Avoid stacking multiple transformation segments
    if (normalized.contains('/upload/c_')) {
      return normalized;
    }

    final quality = ecoMode ? 'q_auto:eco' : 'q_auto:good';
    // Insert /c_limit,w_$width,f_auto,$quality/ after /upload/
    return normalized.replaceFirst('/upload/', '/upload/c_limit,w_$width,f_auto,$quality/');
  }

  /// Avatar-specific: face-detected centered crop with rounded square/circle support
  static String avatar(String url, {int size = 180, bool ecoMode = false}) {
    final normalized = normalize(url);
    if (!normalized.contains('cloudinary.com')) return normalized;

    if (normalized.contains('/upload/c_')) {
      return normalized;
    }

    final quality = ecoMode ? 'q_auto:eco' : 'q_auto:good';
    return normalized.replaceFirst('/upload/', '/upload/c_fill,g_face,w_$size,h_$size,f_auto,$quality/');
  }

  /// Low-Quality Image Placeholder (LQIP) with high-blur for progressive loading
  static String lqip(String url) {
    final normalized = normalize(url);
    if (!normalized.contains('cloudinary.com')) return normalized;

    if (normalized.contains('/upload/c_')) {
      return normalized;
    }

    return normalized.replaceFirst('/upload/', '/upload/c_limit,w_60,e_blur:800,f_auto,q_auto:low/');
  }

  /// Thumbnail for feed cards (optimized down to 280px in eco mode, 380px standard)
  static String thumbnail(String url, {bool ecoMode = false}) =>
      optimized(url, width: ecoMode ? 280 : 380, ecoMode: ecoMode);

  /// Medium card for tablets/carousels (360px in eco mode, 500px standard)
  static String card(String url, {bool ecoMode = false}) =>
      optimized(url, width: ecoMode ? 360 : 500, ecoMode: ecoMode);

  /// Full detail hero view (600px in eco mode, 750px standard instead of heavy 1200px)
  static String detail(String url, {bool ecoMode = false}) =>
      optimized(url, width: ecoMode ? 600 : 750, ecoMode: ecoMode);
}
