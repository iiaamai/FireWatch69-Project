import 'client_headers.dart';
import 'http_client.dart';
import 'session_guard.dart';
import 'token_storage.dart';

class AuthApiService {
  AuthApiService({
    HttpClient? http,
    TokenStorage? tokenStorage,
    SessionGuard? sessionGuard,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _http = http ??
            HttpClient(
              tokenStorage: tokenStorage ?? TokenStorage(),
              sessionGuard: sessionGuard ?? SessionGuard.shared,
              clientId: clientResponder,
            ) {
  }

  final HttpClient _http;
  final TokenStorage _tokenStorage;

  void bindSessionGuard(SessionGuard guard) {
    guard.refreshSession = refreshSession;
  }

  Future<void> _persistSession(Map<String, dynamic> data) async {
    final token = data['accessToken'] as String?;
    if (token != null) {
      await _tokenStorage.writeToken(token);
    }
    final refresh = data['refreshToken'] as String?;
    if (refresh != null) {
      await _tokenStorage.writeRefreshToken(refresh);
    }
  }

  Future<Map<String, dynamic>> register({
    required String accountType,
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
    String? homeAddress,
    String? departmentOrTeam,
  }) async {
    final payload = <String, dynamic>{
      'accountType': accountType,
      'fullName': fullName.trim(),
      'email': email.trim(),
      'password': password,
    };
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      payload['phoneNumber'] = phoneNumber.trim();
    }
    if (homeAddress != null && homeAddress.trim().isNotEmpty) {
      payload['homeAddress'] = homeAddress.trim();
    }
    if (departmentOrTeam != null && departmentOrTeam.trim().isNotEmpty) {
      payload['departmentOrTeam'] = departmentOrTeam.trim();
    }
    final body = await _http.postJson('/auth/register', body: payload, auth: false);
    final data = body['data'] as Map<String, dynamic>;
    await _persistSession(data);
    return data;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final body = await _http.postJson(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
      auth: false,
    );
    final data = body['data'] as Map<String, dynamic>;
    await _persistSession(data);
    return data;
  }

  Future<void> refreshSession() async {
    final refresh = await _tokenStorage.readRefreshToken();
    if (refresh == null || refresh.isEmpty) {
      throw Exception('No refresh token');
    }
    final body = await _http.postJson(
      '/auth/refresh',
      body: {'refreshToken': refresh},
      auth: false,
      skipAuthRetry: true,
    );
    final data = body['data'] as Map<String, dynamic>;
    await _persistSession(data);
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
    final refresh = await _tokenStorage.readRefreshToken();
    try {
      await _http.postJson(
        '/auth/logout',
        body: refresh != null ? {'refreshToken': refresh} : <String, dynamic>{},
        auth: false,
        skipAuthRetry: true,
      );
    } catch (_) {
      /* best-effort */
    }
    await _tokenStorage.clearAll();
  }

  Future<String?> readToken() => _tokenStorage.readToken();

  Future<String?> readRefreshToken() => _tokenStorage.readRefreshToken();
}