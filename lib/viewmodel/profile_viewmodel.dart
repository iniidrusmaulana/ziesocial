import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/profile_model.dart';
import 'package:ziesocial/model/user_model.dart';

class ProfileViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  ProfileViewModel(this._apiClient);

  ProfileModel? _profile;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;

  ProfileModel? get profile => _profile;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  bool _isCompleteProfileResponse(Map<String, dynamic> response) {
    final rawUser = response['user'];
    if (rawUser is! Map) return false;
    final userMap = Map<String, dynamic>.from(rawUser);
    final id = int.tryParse(userMap['id']?.toString() ?? '') ?? 0;
    final username = (userMap['username'] ?? '').toString().trim();
    final name = (userMap['name'] ?? '').toString().trim();
    return id > 0 && username.isNotEmpty && name.isNotEmpty;
  }

  Future<ProfileModel?> fetchProfile({
    required int userId,
    int? currentUserId,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String url = '${ApiConstants.userProfile}?user_id=$userId';
      if (currentUserId != null && currentUserId > 0) {
        url = '$url&current_user_id=$currentUserId';
      }

      final response = await _apiClient.get(url);
      if (!_isCompleteProfileResponse(response)) {
        throw Exception('Respons profil dari server tidak lengkap.');
      }

      final freshProfile = ProfileModel.fromJson(response);
      _profile = freshProfile;
      return freshProfile;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Follow / Unfollow (Fitur 11)
  Future<bool> toggleFollow({
    required int followerId,
    required int followingId,
  }) async {
    if (_profile == null) return false;

    final originalIsFollowing = _profile!.isFollowing;
    final originalFollowers = _profile!.followersCount;

    // Optimistic update
    final newIsFollowing = !originalIsFollowing;
    final newFollowers = newIsFollowing ? originalFollowers + 1 : (originalFollowers - 1).clamp(0, 999999);

    _profile = _profile!.copyWith(
      isFollowing: newIsFollowing,
      followersCount: newFollowers,
    );
    notifyListeners();

    try {
      final response = await _apiClient.post(
        ApiConstants.toggleFollow,
        body: {
          'follower_id': followerId,
          'following_id': followingId,
        },
      );

      _profile = _profile!.copyWith(
        isFollowing: response['is_following'] == true,
        followersCount: int.tryParse(response['followers_count']?.toString() ?? '') ?? newFollowers,
        followingCount: int.tryParse(response['following_count']?.toString() ?? '') ?? _profile!.followingCount,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _profile = _profile!.copyWith(
        isFollowing: originalIsFollowing,
        followersCount: originalFollowers,
      );
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  // Edit Profil: simpan ke backend, lalu ambil ulang GET profil lengkap
  Future<ProfileModel?> updateProfile({
    required int userId,
    required String name,
    required String username,
    String? bio,
    String? avatarPath,
    Uint8List? avatarBytes,
    String? avatarName,
    String? previousAvatar,
  }) async {
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      Map<String, dynamic> response;

      final bool isUploadingAvatar =
          avatarBytes != null || (avatarPath != null && avatarPath.isNotEmpty);
      final String? oldAvatar = previousAvatar ?? _profile?.user.avatar;

      if (isUploadingAvatar) {
        response = await _apiClient.upload(
          ApiConstants.updateProfile,
          filePath: avatarPath,
          fileBytes: avatarBytes,
          fileName: (avatarName != null && avatarName.isNotEmpty)
              ? avatarName
              : 'avatar.jpg',
          fieldName: 'avatar',
          fields: {
            'user_id': userId.toString(),
            'name': name,
            'username': username,
            'bio': bio ?? '',
            'expect_avatar': '1',
          },
        );
      } else {
        response = await _apiClient.post(
          ApiConstants.updateProfile,
          body: {
            'user_id': userId,
            'name': name,
            'username': username,
            'bio': bio ?? '',
          },
        );
      }

      if (!_isCompleteProfileResponse(response)) {
        throw Exception(
          response['message'] ?? 'Respons pembaruan profil tidak lengkap.',
        );
      }

      final updatedUser =
          UserModel.fromJson(Map<String, dynamic>.from(response['user']));

      if (isUploadingAvatar &&
          (updatedUser.avatar.isEmpty ||
              (oldAvatar != null &&
                  oldAvatar.isNotEmpty &&
                  updatedUser.avatar == oldAvatar))) {
        throw Exception('Gagal mengunggah foto profil ke server.');
      }

      // Ambil ulang data profil lengkap dari GET endpoint agar statistik & postingan akurat
      final profileUrl =
          '${ApiConstants.userProfile}?user_id=$userId&current_user_id=$userId';
      final profileResponse = await _apiClient.get(profileUrl);

      if (!_isCompleteProfileResponse(profileResponse)) {
        throw Exception(
          'Profil tersimpan, tetapi gagal memuat ulang data profil lengkap.',
        );
      }

      final freshProfile = ProfileModel.fromJson(profileResponse);
      _profile = freshProfile;
      notifyListeners();
      return freshProfile;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
