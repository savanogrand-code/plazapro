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
  static const campusId = 'fulafia';

  static bool get isConfigured => supabaseAnonKey.isNotEmpty;
}
