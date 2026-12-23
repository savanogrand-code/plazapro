/// Lite web only: paths that need the Android app.
bool isAppOnly(String path) =>
    RegExp(r'^/(events|tickets|services|food|study)(/|$)').hasMatch(path);

/// Where links made for the first version of Plaza go now, or null.
String? legacyRoute(String path) {
  const exact = {
    '/home': '/',
    '/splash': '/',
    '/marketplace': '/market',
    '/explore': '/market',
    '/search': '/market',
    '/listings': '/housing',
    '/map': '/housing/map',
    '/chat': '/chats',
    '/signin': '/sign-in',
    '/login': '/sign-in',
    '/signup': '/sign-up',
    '/favorites': '/saved',
    '/profile-settings': '/settings',
    '/edit-profile': '/profile/edit',
    '/my-listings': '/profile',
    '/my-roommates': '/roommates/requests',
    '/my-tickets': '/tickets',
    '/create-listing': '/create/housing',
    '/create-marketplace-listing': '/create/item',
    '/create-roommate': '/roommates/new',
    '/create-event': '/events/new',
    '/my-hosted-events': '/events/mine',
    '/create-service': '/services/new',
    '/my-kitchen': '/food/mine',
    '/food-cart': '/food/order',
    '/academics': '/study',
    '/academics/downloads': '/study/saved',
    '/upload-material': '/study/new',
    '/upload-academic-material': '/study/new',
  };
  final hit = exact[path];
  if (hit != null) return hit;
  final m = RegExp(r'^/(marketplace|item|listing|chat|roommate|event|service|kitchen|material|material-reader|academics)/([^/]+)$').firstMatch(path);
  if (m == null) return null;
  const base = {
    'marketplace': '/market',
    'item': '/market',
    'listing': '/housing',
    'chat': '/chats',
    'roommate': '/roommates',
    'event': '/events',
    'service': '/services',
    'kitchen': '/food',
    'material': '/study',
    'material-reader': '/study',
    'academics': '/study',
  };
  return '${base[m[1]]}/${m[2]}';
}

/// The in-app page to return to after signing in. Anything else goes home, so
/// a crafted link can't send people elsewhere.
String returnPath(Uri uri) {
  final from = uri.queryParameters['from'];
  return from != null && from.startsWith('/') && !from.startsWith('//') ? from : '/';
}

/// [path] carrying the page to come back to.
String withReturn(String path, String from) =>
    from == '/' ? path : Uri(path: path, queryParameters: {'from': from}).toString();
