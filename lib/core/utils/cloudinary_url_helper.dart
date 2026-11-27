import '../constants/app_constants.dart';

/// Helper to build optimized, secure Cloudinary & self-hosted Supabase imgproxy delivery URLs.
class CloudinaryUrl {
  static const String cloudName = 'drjomxmbv';
  static const String _legacyCloudHost = 'https://uroekdmwwuqfllalhbma.supabase.co';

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

  /// Normalizes URL to HTTPS and migrates legacy cloud Supabase URLs to self-hosted.
  static String normalize(String url) {
    var trimmed = url.trim();
    if (trimmed.startsWith('http://') && !trimmed.startsWith('http://localhost')) {
      trimmed = 'https://${trimmed.substring(7)}';
    }
    if (trimmed.startsWith(_legacyCloudHost)) {
      trimmed = trimmed.replaceFirst(_legacyCloudHost, AppConstants.supabaseUrl);
    }
    return trimmed;
  }

  static bool _isSupabasePublicImage(String normalizedUrl) {
    if (!normalizedUrl.contains('/storage/v1/object/public/')) return false;
    if (normalizedUrl.contains('?')) return false;
    final lower = normalizedUrl.toLowerCase();
    return !lower.endsWith('.pdf') &&
        !lower.endsWith('.mp4') &&
        !lower.endsWith('.mov') &&
        !lower.endsWith('.webm') &&
        !lower.endsWith('.apk') &&
        !lower.endsWith('.m4a') &&
        !lower.endsWith('.mp3');
  }

  static String _supabaseRenderUrl(
    String normalizedUrl, {
    required int width,
    int? height,
    int quality = 75,
    bool cover = false,
  }) {
    final renderBase = normalizedUrl.replaceFirst(
      '/storage/v1/object/public/',
      '/storage/v1/render/image/public/',
    );
    final params = <String>[
      'width=$width',
      if (height != null) 'height=$height',
      if (cover) 'resize=cover',
      'quality=$quality',
    ];
    return '$renderBase?${params.join('&')}';
  }

  /// Takes a raw Cloudinary or Supabase Storage URL and returns an optimized version.
  /// If [ecoMode] is true, uses q_auto:eco (or quality=55 on imgproxy) to cut payload size.
  static String optimized(String url, {int width = 450, bool ecoMode = false}) {
    final normalized = normalize(url);
    if (_isSupabasePublicImage(normalized)) {
      return _supabaseRenderUrl(
        normalized,
        width: width,
        quality: ecoMode ? 55 : 75,
      );
    }
    if (!normalized.contains('cloudinary.com')) return normalized;

    // Avoid stacking multiple transformation segments
    if (normalized.contains('/upload/c_')) {
      return normalized;
    }

    final quality = ecoMode ? 'q_auto:eco' : 'q_auto:good';
    // Insert /c_limit,w_$width,f_auto,$quality/ after /upload/
    return normalized.replaceFirst('/upload/', '/upload/c_limit,w_$width,f_auto,$quality/');
  }

  /// Avatar-specific: face-detected centered crop on Cloudinary or cover crop on imgproxy
  static String avatar(String url, {int size = 180, bool ecoMode = false}) {
    final normalized = normalize(url);
    if (_isSupabasePublicImage(normalized)) {
      return _supabaseRenderUrl(
        normalized,
        width: size,
        height: size,
        quality: ecoMode ? 55 : 75,
        cover: true,
      );
    }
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
    if (_isSupabasePublicImage(normalized)) {
      return _supabaseRenderUrl(normalized, width: 60, quality: 30);
    }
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
