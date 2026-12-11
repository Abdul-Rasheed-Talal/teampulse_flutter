class SupabaseConfig {
  const SupabaseConfig({
    required this.url,
    required this.publishableKey,
  });

  final String url;
  final String publishableKey;

  static const String _defaultUrl = 'https://gxbpnmgmdfscasagabkj.supabase.co';
  static const String _defaultPublishableKey =
      'sb_publishable_jgS2xA6BIe2FPmQJ7x74iQ_-1IE9OzW';

  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _defaultUrl,
  );
  static const String _envKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: _defaultPublishableKey,
  );

  static const SupabaseConfig production = SupabaseConfig(
    url: _envUrl,
    publishableKey: _envKey,
  );
}
