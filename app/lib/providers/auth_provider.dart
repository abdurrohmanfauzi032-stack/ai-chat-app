import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/storage.dart';
import '../models/user.dart';

class AuthProvider extends ChangeNotifier {
  final AppStorage _storage = AppStorage();
  late final ApiClient api;

  bool isInitialized = false;
  bool isLoading = false;
  String? errorMessage;
  UserModel? user;

  AuthProvider() {
    api = ApiClient(baseUrl: AppConfig.defaultBackendUrl);
  }

  bool get isAuthenticated => user != null && api.token != null;
  String get backendUrl => api.baseUrl;

  Future<void> initialize() async {
    api.baseUrl = await _storage.getBackendUrl();
    final savedToken = await _storage.getToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      api.token = savedToken;
      try {
        user = await api.me();
      } on ApiException catch (e) {
        if (e.statusCode == 401) {
          await _storage.clearToken();
          api.token = null;
          user = null;
        } else {
          errorMessage = e.message;
        }
      } catch (_) {
        errorMessage = 'Tidak dapat terhubung ke server saat memuat sesi.';
      }
    }
    isInitialized = true;
    notifyListeners();
  }

  Future<void> updateBackendUrl(String url) async {
    await _storage.saveBackendUrl(url);
    api.baseUrl = await _storage.getBackendUrl();
    errorMessage = null;
    notifyListeners();
  }

  Future<bool> checkServerHealth() => api.checkHealth();

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await api.register(
        name: name,
        email: email,
        password: password,
      );
      api.token = result.token;
      user = result.user;
      await _storage.saveToken(result.token);
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } catch (_) {
      errorMessage = 'Gagal terhubung ke server. Periksa URL backend.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await api.login(email: email, password: password);
      api.token = result.token;
      user = result.user;
      await _storage.saveToken(result.token);
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
      return false;
    } catch (_) {
      errorMessage = 'Gagal terhubung ke server. Periksa URL backend.';
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _storage.clearToken();
    api.token = null;
    user = null;
    errorMessage = null;
    notifyListeners();
  }
}
