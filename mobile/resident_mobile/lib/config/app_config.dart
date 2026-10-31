import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Layer C config from `.env` / `.env.example` (mirrors client VITE_USE_MOCK + VITE_API_URL).
class AppConfig {
  AppConfig._();

  static bool get useMock {
    final raw = dotenv.maybeGet('USE_MOCK') ?? 'false';
    return raw.trim().toLowerCase() == 'true';
  }

  static String get apiBaseUrl {
    const fallback = 'http://10.0.2.2:3000/api';
    final url = dotenv.maybeGet('API_BASE_URL') ?? fallback;
    return url.trim().replaceAll(RegExp(r'/$'), '');
  }

  /// Default map pin for SOS when only address text is captured (Barangay 69 area).
  static const defaultLng = 120.9709;
  static const defaultLat = 14.6177;
}
