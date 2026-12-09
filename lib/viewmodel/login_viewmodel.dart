import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/core/session_storage.dart';
import 'package:ziesocial/model/user_model.dart';

class LoginViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  LoginViewModel(this._apiClient) {
    _restoreSession();
  }

  bool _isLoading = false;
  String? _errorMessage;
  UserModel? _user;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserModel? get user => _user;
  bool get isLoggedIn => _user != null;

  void _restoreSession() {
    try {
      final raw = SessionStorage.readUserJson();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _user = UserModel.fromJson(Map<String, dynamic>.from(decoded));
          notifyListeners();
          _refreshUserFromServer();
        }
      }
    } catch (_) {}
  }

  Future<void> _refreshUserFromServer() async {
    if (_user == null) return;
    final userId = int.tryParse(_user!.id) ?? 0;
    if (userId <= 0) return;

    try {
      final response = await _apiClient.get(
        '${ApiConstants.userProfile}?user_id=$userId',
      );
      if (response['user'] is Map) {
        final freshUser = UserModel.fromJson(
          Map<String, dynamic>.from(response['user']),
        );
        if (freshUser.id.isNotEmpty &&
            freshUser.username.trim().isNotEmpty &&
            freshUser.name.trim().isNotEmpty) {
          updateUser(freshUser);
        }
      }
    } catch (_) {}
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;

    notifyListeners();

    try {
      final response = await _apiClient.post(
        ApiConstants.login,
        body: {
          'email': email,
          'password': password,
        },
      );

      _user = UserModel.fromJson(response['user']);
      SessionStorage.writeUserJson(jsonEncode(_user!.toJson()));
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst(
        'Exception: ',
        '',
      );
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void updateUser(UserModel updatedUser) {
    _user = updatedUser;
    SessionStorage.writeUserJson(jsonEncode(updatedUser.toJson()));
    notifyListeners();
  }

  void logout() {
    _user = null;
    SessionStorage.writeUserJson(null);
    notifyListeners();
  }
}
