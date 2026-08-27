/// Helper to build optimized Cloudinary delivery URLs with transformations.
class CloudinaryUrl {
  static const String _cloudName = 'drjomxmbv';
  
  /// Takes a raw Cloudinary URL and returns an optimized version with f_auto, q_auto, and width
  /// If the URL is not a Cloudinary URL (e.g. Supabase), returns it unchanged (backward compatible)
  static String optimized(String url, {int width = 600}) {
    if (!url.contains('cloudinary.com')) return url;
    // Insert /c_limit,w_$width,f_auto,q_auto/ after /upload/
    return url.replaceFirst('/upload/', '/upload/c_limit,w_$width,f_auto,q_auto/');
  }
  
  /// Avatar-specific: face-detected crop
  static String avatar(String url, {int size = 200}) {
    if (!url.contains('cloudinary.com')) return url;
    return url.replaceFirst('/upload/', '/upload/c_fill,g_face,w_$size,h_$size,f_auto,q_auto/');
  }
  
  /// Thumbnail for feed cards
  static String thumbnail(String url) => optimized(url, width: 400);
  
  /// Full detail view
  static String detail(String url) => optimized(url, width: 1200);
}
