import 'package:flutter/foundation.dart';
/// Build-time configuration. Run with:
///   flutter run --dart-define-from-file=../.env
class Env {
  static const supabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://api.plazapro.shop');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const webAppUrl =
      String.fromEnvironment('WEB_APP_URL', defaultValue: 'https://plazapro.shop');
  static const cloudinaryCloudName =
      String.fromEnvironment('CLOUDINARY_CLOUD_NAME', defaultValue: 'drjomxmbv');
  static const cloudinaryListingPreset =
      String.fromEnvironment('CLOUDINARY_LISTING_PRESET', defaultValue: 'plaza_listings');
  /// Public share pages (plaza_share, Next.js).
  static const shareUrl = String.fromEnvironment('SHARE_URL', defaultValue: 'https://go.plazapro.shop');
  /// Public (pk.) Mapbox token. For production builds use a URL-restricted token.
  static const mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');
  /// Lite web: browsing, posting with photos, profiles, ID checks and chat.
  /// Payments, events, tickets and push live in the Android app.
  static const lite = bool.fromEnvironment('LITE', defaultValue: kIsWeb);
  /// Android app download.
  static const appUrl = String.fromEnvironment('APP_URL', defaultValue: 'https://plazapro.shop/download');
  /// Web push only: Firebase console → Cloud Messaging → Web Push certificates.
  static const fcmVapidKey = String.fromEnvironment('FCM_VAPID_KEY');

  /// Android push: Firebase → Project settings → the shop.plazapro.plaza app →
  /// App ID. Not secret. Without it, the app hides its notification switches.
  static const fcmAndroidAppId = String.fromEnvironment('FCM_ANDROID_APP_ID');

  static bool get isConfigured => supabaseAnonKey.isNotEmpty;
}
