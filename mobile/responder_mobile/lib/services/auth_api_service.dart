import 'http_client.dart';
import 'token_storage.dart';

class AuthApiService {
  AuthApiService({HttpClient? http, TokenStorage? tokenStorage})
      : _http = http ?? HttpClient(tokenStorage: tokenStorage ?? TokenStorage()),
        _tokenStorage = tokenStorage ?? TokenStorage();

  final HttpClient _http;
  final TokenStorage _tokenStorage;

  Future<Map<String, dynamic>> login(String email, String password) async {
    final body = await _http.postJson(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
      auth: false,
    );
    final data = body['data'] as Map<String, dynamic>;
    final token = data['accessToken'] as String;
    await _tokenStorage.writeToken(token);
    return data;
  }

  Future<Map<String, dynamic>> fetchMe() async {
    final body = await _http.getJson('/auth/me');
    return body['data']['user'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> patchMe(Map<String, dynamic> body) async {
    final response = await _http.patchJson('/users/me', body: body);
    return response['data']['user'] as Map<String, dynamic>;
  }

  Future<void> signOut() async {
    await _tokenStorage.writeToken(null);
  }

  Future<String?> readToken() => _tokenStorage.readToken();
}
