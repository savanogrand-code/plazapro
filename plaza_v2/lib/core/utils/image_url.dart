import '../config/env.dart';

/// Returns a delivery URL sized for the slot it is drawn in.
///  - Cloudinary: injects f_auto,q_auto,c_limit,w_N (WebP/AVIF where supported).
///  - Supabase public storage: routes through the imgproxy render endpoint.
///  - Anything else: unchanged.
/// [width] is in physical pixels; it is rounded up to a 160px step so that
/// nearby sizes share one cached derivative (this keeps Cloudinary's
/// transformation count low on the Free plan).
String optimizedImageUrl(String url, {int? width}) {
  final u = url.trim();
  if (u.isEmpty) return u;
  final w = width == null ? null : ((width / 160).ceil() * 160).clamp(160, 2400);

  const marker = '/image/upload/';
  if (u.contains('res.cloudinary.com') && u.contains(marker)) {
    final i = u.indexOf(marker) + marker.length;
    final rest = u.substring(i);
    // Leave URLs that already carry a transformation alone.
    if (RegExp(r'^[a-z]{1,3}_[^/]*,').hasMatch(rest) || rest.startsWith('f_') || rest.startsWith('q_')) return u;
    final t = ['f_auto', 'q_auto', if (w != null) ...['c_limit', 'w_$w']].join(',');
    return '${u.substring(0, i)}$t/$rest';
  }

  const pub = '/storage/v1/object/public/';
  if (u.startsWith(Env.supabaseUrl) && u.contains(pub) && !u.contains('?')) {
    final lower = u.toLowerCase();
    if (!RegExp(r'\.(jpe?g|png|webp|heic|gif)$').hasMatch(lower)) return u;
    final render = u.replaceFirst(pub, '/storage/v1/render/image/public/');
    return w == null ? '$render?quality=75' : '$render?width=$w&quality=75&resize=contain';
  }
  return u;
}
