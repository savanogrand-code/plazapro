import 'package:flutter/foundation.dart' show kIsWeb;
import '../config/env.dart';

/// The widths photos come in. Few, so phones of nearly the same size share one copy, and it is often waiting close
/// by already. The landing page, web/index.html and the share pages use the same ones.
const _widths = [160, 320, 480, 640, 800, 1200, 1600, 2400];
int photoWidth(num pixels) => _widths.firstWhere((w) => w >= pixels, orElse: () => _widths.last);

bool hasPicture(String? url) => url?.isNotEmpty ?? false;

/// The address of a photo, made just big enough for where it is shown ([width] in physical pixels).
/// Cloudinary, our own storage and Unsplash can do that; anything else comes as it is.
String optimizedImageUrl(String url, {int? width}) {
  final u = url.trim();
  if (u.isEmpty) return u;
  final w = width == null ? null : photoWidth(width);

  const marker = '/image/upload/';
  if (u.contains('res.cloudinary.com') && u.contains(marker)) {
    final i = u.indexOf(marker) + marker.length;
    final rest = u.substring(i);
    // Leave URLs that already carry a transformation alone.
    if (RegExp(r'^[a-z]{1,3}_[^/]*,').hasMatch(rest) || rest.startsWith('f_') || rest.startsWith('q_')) return u;
    // Browsers ask for photos in two ways, and only the first page's way says it takes WebP. So the web says it here,
    // and web/index.html and the app share one copy.
    // On a card nobody sees the difference, and it's a quarter less to download
    final t = [kIsWeb ? 'f_webp' : 'f_auto', w != null && w <= 640 ? 'q_auto:eco' : 'q_auto', if (w != null) ...['c_limit', 'w_$w']].join(',');
    return '${u.substring(0, i)}$t/$rest';
  }

  const pub = '/storage/v1/object/public/';
  if (u.startsWith(Env.supabaseUrl) && u.contains(pub) && !u.contains('?')) {
    final lower = u.toLowerCase();
    if (!RegExp(r'\.(jpe?g|png|webp|heic|gif)$').hasMatch(lower)) return u;
    final render = u.replaceFirst(pub, '/storage/v1/render/image/public/');
    // Cloudflare keeps the first answer for everyone. Older apps ask for quality 75 without saying they take WebP, so
    // that address gives big JPEGs. Only pages that do say it may ask for 70.
    return w == null ? '$render?quality=70' : '$render?width=$w&quality=70&resize=contain';
  }

  if (w != null && u.startsWith('https://images.unsplash.com/')) {
    final at = Uri.tryParse(u);
    if (at != null) return '${at.replace(queryParameters: {...at.queryParameters, 'auto': 'format', 'w': '$w', 'q': '70'})}';
  }
  return u;
}
