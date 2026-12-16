import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Result of "Test connection".
class ConnectionResult {
  final bool ok;
  final String message;
  const ConnectionResult(this.ok, this.message);
}

/// The "Server URL" setting (+ demo/mock switch), saved in shared_preferences
/// and read by ApiService on every request.
class ServerConfig {
  ServerConfig._();

  static const _urlKey = 'server_url';
  static const _mockKey = 'use_mock_data';

  static String _baseUrl = AppConfig.defaultBaseUrl;
  static bool _useMock = false;

  static String get baseUrl => _baseUrl;
  static bool get useMock => _useMock;

  /// http://host/internship_api  (folder that also holds uploads/)
  static String get serverRoot => rootOf(_baseUrl);

  /// Called once in main() before runApp.
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _baseUrl = p.getString(_urlKey) ?? AppConfig.defaultBaseUrl;
    _useMock = p.getBool(_mockKey) ?? false;
  }

  static Future<void> save(String url) async {
    _baseUrl = normalize(url);
    final p = await SharedPreferences.getInstance();
    await p.setString(_urlKey, _baseUrl);
  }

  static Future<void> setUseMock(bool v) async {
    _useMock = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_mockKey, v);
  }

  static Future<void> reset() => save(AppConfig.defaultBaseUrl);

  /// Accepts "10.0.0.5", "http://10.0.0.5", "http://10.0.0.5/internship_api" or the full URL
  /// and returns "http://10.0.0.5/internship_api/index.php".
  static String normalize(String input) {
    var u = input.trim();
    if (u.isEmpty) return AppConfig.defaultBaseUrl;
    if (!u.startsWith(RegExp(r'https?://', caseSensitive: false))) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    final uri = Uri.tryParse(u);
    if (uri == null) return u;
    final path = uri.path;
    if (path.isEmpty) return '$u/internship_api/index.php';
    if (path.endsWith('.php')) return u;
    return '$u/index.php';
  }

  /// ".../internship_api/index.php" → ".../internship_api"
  static String rootOf(String url) {
    var u = url;
    if (u.endsWith('/index.php')) u = u.substring(0, u.length - '/index.php'.length);
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// Full URL of an uploaded file. [url] (the API's *_url key) wins; a relative
  /// "uploads/..." path is resolved against the current server; anything else
  /// (http URL or local file path in demo mode) is returned unchanged.
  static String? media(String? url, [String? path]) {
    final u = (url != null && url.isNotEmpty) ? url : path;
    if (u == null || u.isEmpty) return null;
    if (u.startsWith('uploads/')) return '$serverRoot/$u';
    return u;
  }

  /// GET {url}/health  →  checks that the URL answers with the InternTrack API and the database works.
  static Future<ConnectionResult> test(String url) async {
    final base = normalize(url);
    try {
      final res = await http.get(Uri.parse('$base/health')).timeout(const Duration(seconds: 8));
      Map<String, dynamic>? body;
      try {
        body = jsonDecode(res.body) as Map<String, dynamic>;
      } catch (_) {}
      if (body == null) {
        return ConnectionResult(false, 'The server answered (HTTP ${res.statusCode}) but it is not the InternTrack API. Check the path.');
      }
      if (body['success'] == true) {
        final d = (body['data'] as Map?) ?? {};
        return ConnectionResult(true, 'Connected to ${d['app'] ?? 'the API'} · database ${d['database'] ?? 'OK'}');
      }
      return ConnectionResult(false, body['message']?.toString() ?? 'The API returned an error (${res.statusCode})');
    } on TimeoutException {
      return const ConnectionResult(false, 'No answer after 8 seconds. Is the phone on the same Wi-Fi as the laptop, and is Apache running?');
    } on SocketException catch (e) {
      return ConnectionResult(false, 'Cannot reach the server (${e.osError?.message ?? e.message}). Check the IP address.');
    } on http.ClientException catch (e) {
      return ConnectionResult(false, 'Cannot reach the server: ${e.message}');
    } on FormatException {
      return const ConnectionResult(false, 'This is not a valid URL.');
    } catch (e) {
      return ConnectionResult(false, 'Connection failed: $e');
    }
  }
}
