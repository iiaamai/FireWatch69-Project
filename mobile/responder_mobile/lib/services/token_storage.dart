import 'package:shared_preferences/shared_preferences.dart';

const _tokenKey = 'fw69_responder_access_token';

class TokenStorage {
  TokenStorage({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _store async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<String?> readToken() async {
    final prefs = await _store;
    return prefs.getString(_tokenKey);
  }

  Future<void> writeToken(String? token) async {
    final prefs = await _store;
    if (token == null || token.isEmpty) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, token);
    }
  }
}
