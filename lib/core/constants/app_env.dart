import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class AppEnv {
  static String _value(String key) =>
      dotenv.isInitialized ? dotenv.env[key]?.trim() ?? '' : '';

  static String get apiBaseUrl => _value('API_BASE_URL');
  static String get googleClientId => _value('GOOGLE_CLIENT_ID');
  static String get googleServerClientId => _value('GOOGLE_SERVER_CLIENT_ID');
  static String get facebookAppId => _value('FACEBOOK_APP_ID');
}
