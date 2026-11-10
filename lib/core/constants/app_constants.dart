/// Plaza App — Global Configuration & Environment Settings
class AppConstants {
  AppConstants._();

  static const String appName = 'Plaza';
  static const String appTagline = 'Find housing. Trade safely. Only verified.';

  // Supabase Configuration (Public Client Safe)
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://uroekdmwwuqfllalhbma.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODU4MTMwOTMsImV4cCI6MjEwMTM4OTA5M30.JdxGFWjr3JV4vV-tb6zuTpXiaoTz1xg1QAu5NH4PBSs',
  );

  // Resend Email API & Verified Senders (plazapro.shop)
  static const String resendApiKey = String.fromEnvironment('RESEND_API_KEY');
  static const String emailNoreply = 'noreply@plazapro.shop';
  static const String emailNotification = 'notification@plazapro.shop';
  static const String emailCustomer = 'customer@plazapro.shop';
  static const String resendSenderEmail = String.fromEnvironment(
    'RESEND_SENDER_EMAIL',
    defaultValue: 'notification@plazapro.shop',
  );
  static const String resendSenderName = String.fromEnvironment(
    'RESEND_SENDER_NAME',
    defaultValue: 'Plaza FULAFIA',
  );
  static const String resendFallbackSender = String.fromEnvironment(
    'RESEND_FALLBACK_SENDER',
    defaultValue: 'onboarding@resend.dev',
  );

  // Termii SMS & OTP Gateway (Loaded securely via .env / Supabase Edge Functions)
  // N-Alert is Termii's pre-registered generic sender — whitelisted across all Nigerian
  // networks (MTN, Airtel, Glo, 9mobile) and bypasses carrier DND filtering.
  // OE Alert is a custom sender but frequently dropped silently by carriers.
  static const String termiiApiKey = String.fromEnvironment('TERMII_API_KEY');
  static const String termiiDefaultSenderId = String.fromEnvironment(
    'TERMII_DEFAULT_SENDER_ID',
    defaultValue: 'OE Alert', // Approved active sender ID on BT-Links Termii account
  );
  static const String termiiCustomSenderId = String.fromEnvironment(
    'TERMII_CUSTOM_SENDER_ID',
    defaultValue: 'OE Alert',
  );
  // 'dnd' channel bypasses Nigerian carrier DND filters across MTN, Airtel, Glo, 9mobile
  static const String termiiChannel = String.fromEnvironment(
    'TERMII_CHANNEL',
    defaultValue: 'dnd',
  );

  // Mapbox Interactive Map (Loaded securely via .env)
  static const String mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');

  // Cloudinary Media Configuration
  static const String cloudinaryCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'drjomxmbv',
  );
  static const String cloudinaryApiKey = String.fromEnvironment(
    'CLOUDINARY_API_KEY',
    defaultValue: '695925973387586',
  );
  static const String cloudinaryUploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'plaza_housing_videos',
  );

  // Paystack Payment Gateway (Client Public Key)
  static const String paystackPublicKey = String.fromEnvironment(
    'PAYSTACK_PUBLIC_KEY',
    defaultValue: 'pk_live_76af78ebcff171da6430add788f5f9af7b28dd75',
  );

  // Web App & Domain
  static const String webAppUrl = String.fromEnvironment(
    'WEB_APP_URL',
    defaultValue: 'https://app.plazapro.shop',
  );
  static const String landingUrl = String.fromEnvironment(
    'LANDING_URL',
    defaultValue: 'https://plazapro.shop',
  );
  static const String adminPortalUrl = String.fromEnvironment(
    'ADMIN_PORTAL_URL',
    defaultValue: 'https://admin.plazapro.shop',
  );

  // Hidden Staff Access Gateway
  static const String adminGatewayKey = String.fromEnvironment('ADMIN_GATEWAY_KEY');
}
