import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import 'data_sync.dart';
import 'mock_backend.dart';

/// Error returned from the API (message is shown to the user)
class ApiException implements Exception {
  final String message;
  final int statusCode;
  ApiException(this.message, [this.statusCode = 0]);
  @override
  String toString() => message;
}

/// Single place where all HTTP calls to the PHP backend happen.
/// The base URL is read on every request from the saved "Server URL" setting
/// ([AppConfig.baseUrl]); when demo mode is on ([AppConfig.useMockData]) calls go to [MockBackend].
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const _tokenKey = 'auth_token';
  String? _token;

  /// Called when the server says the token is invalid (401)
  void Function()? onUnauthorized;

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
  }

  Future<void> saveToken(String? token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, token);
    }
  }

  bool get hasToken => _token != null;

  Map<String, String> get _authHeaders => {
        'Accept': 'application/json',
        'Cache-Control': 'no-cache',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Map<String, String> get _headers => {'Content-Type': 'application/json', ..._authHeaders};

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = query?.map((k, v) => MapEntry(k, v.toString()))
      ?..removeWhere((k, v) => v.isEmpty || v == 'null');
    return Uri.parse('${AppConfig.baseUrl}$path').replace(queryParameters: (q == null || q.isEmpty) ? null : q);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => AppConfig.useMockData
      ? _mock('GET', path, query: query)
      : _send(() => http.get(_uri(path, query), headers: _headers));

  /// [timeout]: default 20 s; longer for calls that wait on another server (e.g. /auth/forgot sends an e-mail).
  Future<dynamic> post(String path, [Map<String, dynamic>? body, Duration? timeout]) => _write(
      path,
      () => AppConfig.useMockData
          ? _mock('POST', path, body: body)
          : _send(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})),
              timeout: timeout ?? const Duration(seconds: 20)));

  Future<dynamic> put(String path, [Map<String, dynamic>? body]) => _write(
      path,
      () => AppConfig.useMockData
          ? _mock('PUT', path, body: body)
          : _send(() => http.put(_uri(path), headers: _headers, body: jsonEncode(body ?? {}))));

  Future<dynamic> delete(String path) => _write(
      path,
      () => AppConfig.useMockData
          ? _mock('DELETE', path)
          : _send(() => http.delete(_uri(path), headers: _headers)));

  /// Every successful write tells the whole app that server data changed ([DataSync]),
  /// so all open screens (and the ones underneath) re-fetch. Login / register / logout excluded.
  Future<dynamic> _write(String path, Future<dynamic> Function() call) async {
    final res = await call();
    if (!path.startsWith('/auth/')) DataSync.instance.changed();
    return res;
  }

  /// Multipart upload (field `file`, SPEC section 5 "Uploads").
  /// Demo mode: the mock receives {"file": <local path>} and stores the path.
  Future<dynamic> upload(String path, String filePath, {Map<String, String>? fields}) =>
      _write(path, () => _upload(path, filePath, fields));

  Future<dynamic> _upload(String path, String filePath, Map<String, String>? fields) async {
    if (AppConfig.useMockData) return _mock('POST', path, body: {'file': filePath, ...?fields});
    final file = File(filePath);
    if (!await file.exists()) throw ApiException('The selected file could not be read.');
    return _send(() async {
      final req = http.MultipartRequest('POST', _uri(path))
        ..headers.addAll(_authHeaders)
        ..fields.addAll(fields ?? const {})
        ..files.add(await http.MultipartFile.fromPath('file', filePath));
      return http.Response.fromStream(await req.send());
    }, timeout: const Duration(seconds: 90));
  }

  /// MOCK MODE: the same request is answered by the in-memory MockBackend (~400 ms delay).
  /// Body and response go through jsonEncode/jsonDecode so the app sees exactly
  /// what a real HTTP call would return.
  Future<dynamic> _mock(String method, String path, {Map<String, dynamic>? query, Map<String, dynamic>? body}) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final q = <String, String>{};
    query?.forEach((k, v) {
      final s = v?.toString() ?? '';
      if (s.isNotEmpty && s != 'null') q[k] = s;
    });
    final b = body == null ? null : jsonDecode(jsonEncode(body)) as Map<String, dynamic>;
    final res = MockBackend.instance.handle(method, path, q, b, _token);
    final decoded = jsonDecode(jsonEncode(res.body)) as Map<String, dynamic>;
    return _handle(res.statusCode, decoded);
  }

  /// Returns the full decoded body ({success, message, data})
  Future<dynamic> _send(Future<http.Response> Function() call, {Duration timeout = const Duration(seconds: 20)}) async {
    http.Response res;
    try {
      res = await call().timeout(timeout);
    } on SocketException {
      throw ApiException('Cannot reach the server at ${AppConfig.baseUrl}. '
          'Check the Wi-Fi and the Server URL in Settings.');
    } on http.ClientException {
      throw ApiException('Cannot reach the server at ${AppConfig.baseUrl}. '
          'Check the Wi-Fi and the Server URL in Settings.');
    } on TimeoutException {
      throw ApiException('The request timed out, please try again.');
    }

    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
          res.statusCode == 413
              ? 'The file is too large for the server.'
              : 'Unexpected response from the server (${res.statusCode}). Check the Server URL in Settings.',
          res.statusCode);
    }
    return _handle(res.statusCode, body);
  }

  Future<dynamic> _handle(int statusCode, Map<String, dynamic> body) async {
    if (statusCode == 401 && _token != null) {
      await saveToken(null);
      onUnauthorized?.call();
    }
    if (body['success'] != true) {
      throw ApiException(body['message']?.toString() ?? 'Something went wrong', statusCode);
    }
    return body;
  }
}
