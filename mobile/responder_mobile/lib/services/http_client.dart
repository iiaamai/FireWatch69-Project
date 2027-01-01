import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../utils/user_facing_error.dart';
import 'client_headers.dart';
import 'session_guard.dart';
import 'token_storage.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.details});

  final String message;
  final int? statusCode;
  final dynamic details;

  @override
  String toString() => message;
}

class HttpClient {
  HttpClient({
    TokenStorage? tokenStorage,
    http.Client? client,
    SessionGuard? sessionGuard,
    String clientId = clientResponder,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _client = client ?? http.Client(),
        _sessionGuard = sessionGuard ?? SessionGuard.shared,
        _clientId = clientId;

  final TokenStorage _tokenStorage;
  final http.Client _client;
  final SessionGuard _sessionGuard;
  final String _clientId;

  static const _noRetryPaths = ['/auth/login', '/auth/register', '/auth/refresh', '/auth/logout'];

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? query,
    bool auth = true,
    bool skipAuthRetry = false,
  }) async {
    return _request('GET', path, query: query, auth: auth, skipAuthRetry: skipAuthRetry);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool skipAuthRetry = false,
    Future<void>? abortTrigger,
  }) async {
    return _request('POST', path, body: body, auth: auth, skipAuthRetry: skipAuthRetry, abortTrigger: abortTrigger);
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    bool skipAuthRetry = false,
  }) async {
    return _request('PATCH', path, body: body, auth: auth, skipAuthRetry: skipAuthRetry);
  }

  bool _shouldRetry(String path) {
    return !_noRetryPaths.any((p) => path.startsWith(p));
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool auth = true,
    bool skipAuthRetry = false,
    Future<void>? abortTrigger,
  }) async {
    var result = await _send(method, path, query: query, body: body, auth: auth, abortTrigger: abortTrigger);
    if (
        !skipAuthRetry &&
        auth &&
        result.statusCode == 401 &&
        _shouldRetry(path)) {
      final refreshed = await _sessionGuard.tryRefresh();
      if (refreshed) {
        result = await _send(method, path, query: query, body: body, auth: auth, abortTrigger: abortTrigger);
      }
    }

    if (result.statusCode < 200 || result.statusCode >= 300) {
      if (!skipAuthRetry && auth && result.statusCode == 401 && _shouldRetry(path)) {
        _sessionGuard.notifySessionExpired();
      }
      throw ApiException(
        userFacingMessage(
          statusCode: result.statusCode,
          serverMessage: result.message,
        ),
        statusCode: result.statusCode,
        details: result.details,
      );
    }

    return result.decoded;
  }

  Future<_HttpResult> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    bool auth = true,
    Future<void>? abortTrigger,
  }) async {
    final base = AppConfig.apiBaseUrl;
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      clientHeaderName: _clientId,
    };
    if (auth) {
      final token = await _tokenStorage.readToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    try {
      http.Response response;
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers);
        case 'POST':
          if (abortTrigger == null) {
            response = await _client.post(uri, headers: headers, body: body == null ? null : jsonEncode(body));
          } else {
            final request = http.AbortableRequest('POST', uri, abortTrigger: abortTrigger);
            request.headers.addAll(headers);
            if (body != null) request.body = jsonEncode(body);
            response = await http.Response.fromStream(await _client.send(request));
          }
        case 'PATCH':
          response = await _client.patch(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
        default:
          throw ApiException('Something went wrong. Please try again.');
      }

      Map<String, dynamic> decoded = {};
      if (response.body.isNotEmpty) {
        final parsed = jsonDecode(response.body);
        if (parsed is Map<String, dynamic>) {
          decoded = parsed;
        }
      }

      return _HttpResult(
        statusCode: response.statusCode,
        decoded: decoded,
        message: decoded['message'] as String?,
        details: decoded['details'],
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(userFacingMessage(error: e), statusCode: isNetworkFailure(e) ? 0 : null);
    }
  }
}

class _HttpResult {
  _HttpResult({
    required this.statusCode,
    required this.decoded,
    this.message,
    this.details,
  });

  final int statusCode;
  final Map<String, dynamic> decoded;
  final String? message;
  final dynamic details;
}
