class AppConfig {
  static const String version = '1.0.17';
  static const String buildNumber = '10018';
  static const String displayVersion = 'v$version ($buildNumber)';
  static const String privacyPolicyUrl = 'https://hun01usar.hu/privacy';
}

class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://embicteneumubwlqqfik.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_Vt7KtNGznwvPrDRr5VEn0Q_r-Z6sas1',
  );
}
