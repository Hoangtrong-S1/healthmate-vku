import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Application environment configuration loaded from `--dart-define-from-file=.env`
/// or bundled `.env` assets when available.
///
/// When Supabase keys are absent or placeholder values, the app runs smoothly
/// in Local Offline Mode so developers and evaluators can test every screen
/// immediately without external credentials.
class AppConfig {
  const AppConfig._();

  static const String _defineUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String _defineAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static String get supabaseUrl {
    if (_defineUrl.trim().isNotEmpty) return _defineUrl.trim();
    return dotenv.isInitialized
        ? (dotenv.env['SUPABASE_URL']?.trim() ?? '')
        : '';
  }

  static String get supabaseAnonKey {
    if (_defineAnonKey.trim().isNotEmpty) return _defineAnonKey.trim();
    return dotenv.isInitialized
        ? (dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '')
        : '';
  }

  static bool get hasSupabaseCredentials =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('your-project-id') &&
      !supabaseAnonKey.contains('your_supabase_anon_key');

  static Future<void> load() async {
    if (_defineUrl.trim().isNotEmpty && _defineAnonKey.trim().isNotEmpty) {
      return;
    }
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      try {
        await dotenv.load(fileName: '.env.example');
      } catch (e) {
        debugPrint('AppConfig: running without .env file ($e)');
      }
    }
  }
}
