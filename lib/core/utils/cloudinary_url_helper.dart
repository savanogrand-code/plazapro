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
  /// If the URL is not a Cloudinary URL, returns the normalized URL unchanged.
  static String optimized(String url, {int width = 600}) {
    final normalized = normalize(url);
    if (!normalized.contains('cloudinary.com')) return normalized;

    // Avoid stacking multiple transformation segments
    if (normalized.contains('/upload/c_')) {
      return normalized;
    }

    // Insert /c_limit,w_$width,f_auto,q_auto/ after /upload/
    return normalized.replaceFirst('/upload/', '/upload/c_limit,w_$width,f_auto,q_auto/');
  }

  /// Avatar-specific: face-detected centered crop with rounded square/circle support
  static String avatar(String url, {int size = 200}) {
    final normalized = normalize(url);
    if (!normalized.contains('cloudinary.com')) return normalized;

    if (normalized.contains('/upload/c_')) {
      return normalized;
    }

    return normalized.replaceFirst('/upload/', '/upload/c_fill,g_face,w_$size,h_$size,f_auto,q_auto/');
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

  /// Thumbnail for feed cards (400px width)
  static String thumbnail(String url) => optimized(url, width: 400);

  /// Medium card for tablets/carousels (600px width)
  static String card(String url) => optimized(url, width: 600);

  /// Full detail hero view (1200px width)
  static String detail(String url) => optimized(url, width: 1200);
}
