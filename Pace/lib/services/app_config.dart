/// Values supplied at run time with Flutter's --dart-define options.
///
/// Keep real project keys out of source control. The publishable key is meant
/// to be used by client apps; database Row Level Security protects the rows.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static const authCallbackUri = 'pace://login-callback/';

  static bool get hasSupabaseConfig =>
      supabaseUrl.startsWith('https://') && supabasePublishableKey.isNotEmpty;
}
