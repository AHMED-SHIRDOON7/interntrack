import 'services/server_config.dart';

/// =============================================================
///  APP CONFIGURATION
///  The server address is NOT hard-coded any more: it is the
///  "Server URL" setting (Settings screen / link on the Login screen),
///  saved on the phone. Examples:
///   - Real phone on Wi-Fi:  http://<laptop-IP>/internship_api/index.php
///   - Android Emulator:     http://10.0.2.2/internship_api/index.php
/// =============================================================
class AppConfig {
  /// Default server (the laptop running XAMPP on the Wi-Fi network).
  static const String defaultBaseUrl = 'http://192.168.10.115/internship_api/index.php';

  /// Current API base URL (saved setting, read at runtime: a new Wi-Fi IP never needs a rebuild).
  static String get baseUrl => ServerConfig.baseUrl;

  /// false (default) = the real PHP + MySQL API at [baseUrl].
  /// true  = offline demo: fake in-memory data (lib/services/mock_backend.dart), no server needed.
  /// Switchable in Settings ("Demo mode"); saved with the server URL.
  static bool get useMockData => ServerConfig.useMock;

  /// Name of the placement agency (middleman) — change it in one place.
  static const String agencyName = 'Placement Agency';

  static const String appName = 'InternTrack';
  static const String appTagline = 'Internship Placement & Tracking System';
  static const String projectTitle =
      'Design and Implementation of Mobile App Internship Placement and Tracking System';
  static const String version = '2.1.0';
}
