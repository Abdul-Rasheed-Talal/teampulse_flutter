import 'package:shared_preferences/shared_preferences.dart';

class SupabaseConfig {
  const SupabaseConfig({
    required this.url,
    required this.anonKey,
  });

  final String url;
  final String anonKey;

  bool get isValid =>
      url.trim().startsWith('http') && anonKey.trim().length > 20;

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static const String _prefUrlKey = 'teampulse_supabase_url';
  static const String _prefKeyKey = 'teampulse_supabase_anon_key';

  static Future<SupabaseConfig?> load() async {
    if (_envUrl.isNotEmpty && _envAnonKey.isNotEmpty) {
      final cfg = SupabaseConfig(url: _envUrl, anonKey: _envAnonKey);
      if (cfg.isValid) return cfg;
    }

    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString(_prefUrlKey) ?? '';
    final key = prefs.getString(_prefKeyKey) ?? '';
    if (url.isNotEmpty && key.isNotEmpty) {
      final cfg = SupabaseConfig(url: url, anonKey: key);
      if (cfg.isValid) return cfg;
    }
    return null;
  }

  static Future<void> save(SupabaseConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrlKey, config.url.trim());
    await prefs.setString(_prefKeyKey, config.anonKey.trim());
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUrlKey);
    await prefs.remove(_prefKeyKey);
  }
}
