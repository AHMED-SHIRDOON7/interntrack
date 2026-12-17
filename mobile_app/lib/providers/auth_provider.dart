import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/api_service.dart';
import '../services/repository.dart';

/// Holds the logged-in account (any of the 3 roles) for the whole app.
class AuthProvider extends ChangeNotifier {
  final _api = ApiService.instance;

  AppUser? _user;
  bool _initializing = true;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get initializing => _initializing;

  /// Message shown when the server rejects the saved token (JWT expired, tampered or account blocked).
  static const sessionExpiredMessage = 'Session expired, please sign in again';

  /// UI hook (set in main.dart): back to Login with a clean stack + snackbar.
  void Function()? onSessionExpired;

  AuthProvider() {
    // ApiService has already deleted the saved token when this runs.
    _api.onUnauthorized = () {
      final hadSession = _user != null || _initializing; // also a saved token that expired while the app was closed
      _user = null;
      notifyListeners();
      if (hadSession) onSessionExpired?.call();
    };
  }

  /// On app start: restore the token and fetch the user.
  Future<void> init() async {
    await _api.loadToken();
    if (_api.hasToken) {
      try {
        _user = await Repo.me();
      } catch (_) {
        await _api.saveToken(null);
      }
    }
    _initializing = false;
    notifyListeners();
  }

  Future<void> login(String email, String password, String role) async {
    final d = await Repo.login(email, password, role);
    await _api.saveToken(d['token'] as String);
    _user = AppUser.fromJson((d['user'] as Map).cast<String, dynamic>());
    notifyListeners();
  }

  /// Registers and logs in (account starts as `pending`). Returns the server message.
  Future<String> register(String role, Map<String, dynamic> data) async {
    final res = role == Roles.company ? await Repo.registerCompany(data) : await Repo.registerStudent(data);
    final d = (res['data'] as Map).cast<String, dynamic>();
    await _api.saveToken(d['token'] as String);
    _user = AppUser.fromJson((d['user'] as Map).cast<String, dynamic>());
    notifyListeners();
    return res['message'].toString();
  }

  Future<void> refresh() async {
    _user = await Repo.me();
    notifyListeners();
  }

  Future<String> _apply(Future<(AppUser, String)> call) async {
    final (u, msg) = await call;
    _user = u;
    notifyListeners();
    return msg;
  }

  Future<String> updateProfile(Map<String, dynamic> data) => _apply(Repo.updateProfile(data));
  Future<String> uploadPhoto(String path) => _apply(Repo.uploadPhoto(path));
  Future<String> removePhoto() => _apply(Repo.deletePhoto());
  Future<String> uploadCover(String path) => _apply(Repo.uploadCover(path));
  Future<String> removeCover() => _apply(Repo.deleteCover());
  Future<String> uploadCv(String path) => _apply(Repo.uploadCv(path));

  /// The server keeps no sessions (stateless JWT): logout = forget the saved token.
  /// POST /auth/logout is still called (best effort) so the API contract stays the same.
  Future<void> logout() async {
    try {
      await Repo.logout();
    } catch (_) {}
    await _api.saveToken(null);
    _user = null;
    notifyListeners();
  }
}
