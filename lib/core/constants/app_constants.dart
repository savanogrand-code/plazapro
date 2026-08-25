/// Plaza App — Global Constants
class AppConstants {
  AppConstants._();

  static const String appName = 'Plaza';
  static const String appTagline = 'Find housing. Trade safely. Only verified.';

  // Supabase — Replace with your actual credentials
  static const String supabaseUrl = 'https://uroekdmwwuqfllalhbma.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODU4MTMwOTMsImV4cCI6MjEwMTM4OTA5M30.JdxGFWjr3JV4vV-tb6zuTpXiaoTz1xg1QAu5NH4PBSs';

  // Resend Email API
  static const String resendApiKey = String.fromEnvironment(
    'RESEND_API_KEY',
    defaultValue: 're_8ne5s2eA_LP3y9DgvhREheHWEU6GPMnyi',
  );
  static const String resendSenderEmail = 'notifications@plazapro.shop';
  static const String resendSenderName = 'Plaza FULAFIA';
  static const String resendFallbackSender = 'onboarding@resend.dev';
  static const String webAppUrl = 'https://plazapro.shop';
}
