import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/user_model.dart';
import 'package:ziesocial/viewmodel/create_post_viewmodel.dart';

class PostViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  PostViewModel(this._apiClient);

  List<PostModel> _posts = [];
  List<UserModel> _users = [];
  final Set<int> _bookmarkedPostIds = {};
  final Set<int> _archivedPostIds = {};
  bool _isLoading = false;
  String? _errorMessage;

  List<PostModel> get posts => _posts;
  List<UserModel> get users => _users;
  Set<int> get bookmarkedPostIds => _bookmarkedPostIds;
  Set<int> get archivedPostIds => _archivedPostIds;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasPosts => _posts.isNotEmpty;

  bool isBookmarked(int postId) => _bookmarkedPostIds.contains(postId);

  bool toggleBookmark(int postId) {
    final bool added;
    if (_bookmarkedPostIds.contains(postId)) {
      _bookmarkedPostIds.remove(postId);
      added = false;
    } else {
      _bookmarkedPostIds.add(postId);
      added = true;
    }
    notifyListeners();
    return added;
  }

  Future<void> fetchPosts({int? currentUserId}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String url = ApiConstants.readPosts;
      if (currentUserId != null && currentUserId > 0) {
        url = '$url?current_user_id=$currentUserId';
      }

      final response = await _apiClient.get(url);

      if (response['data'] is List) {
        final list = response['data'] as List;
        _posts = list
            .map((item) => PostModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      } else {
        _posts = [];
      }

      await fetchUsers(currentUserId: currentUserId);
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchUsers({int? currentUserId, String query = ''}) async {
    try {
      String url = ApiConstants.searchUsers;
      final params = <String>[];
      if (currentUserId != null && currentUserId > 0) {
        params.add('current_user_id=$currentUserId');
      }
      if (query.trim().isNotEmpty) {
        params.add('q=${Uri.encodeQueryComponent(query.trim())}');
      }
      if (params.isNotEmpty) {
        url = '$url?${params.join('&')}';
      }

      final response = await _apiClient.get(url);
      if (response['data'] is List) {
        final list = response['data'] as List;
        _users = list
            .map((item) => UserModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> refresh({int? currentUserId}) async {
    await fetchPosts(currentUserId: currentUserId);
  }

  Future<bool> toggleLike({
    required int userId,
    required int postId,
  }) async {
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index == -1) return false;

    final currentPost = _posts[index];
    final bool originalLiked = currentPost.isLiked;
    final int originalCount = currentPost.likeCount;

    final bool newLiked = !originalLiked;
    final int newCount =
        newLiked ? (originalCount + 1) : (originalCount - 1).clamp(0, 999999);

    _posts[index] = currentPost.copyWith(
      isLiked: newLiked,
      likeCount: newCount,
    );
    notifyListeners();

    try {
      final response = await _apiClient.post(
        ApiConstants.toggleLike,
        body: {
          'user_id': userId,
          'post_id': postId,
        },
      );

      final bool serverLiked = response['is_liked'] == true;
      final int serverCount =
          int.tryParse(response['like_count']?.toString() ?? '') ?? newCount;

      _posts[index] = _posts[index].copyWith(
        isLiked: serverLiked,
        likeCount: serverCount,
      );
      notifyListeners();
      return true;
    } catch (e) {
      _posts[index] = currentPost.copyWith(
        isLiked: originalLiked,
        likeCount: originalCount,
      );
      notifyListeners();
      return false;
    }
  }

  Future<bool?> toggleFollowAuthor({
    required int followerId,
    required int followingId,
  }) async {
    if (followerId <= 0 || followingId <= 0 || followerId == followingId) {
      return null;
    }

    try {
      final response = await _apiClient.post(
        ApiConstants.toggleFollow,
        body: {
          'follower_id': followerId,
          'following_id': followingId,
        },
      );

      final bool isFollowing = response['is_following'] == true;
      for (int i = 0; i < _posts.length; i++) {
        final author = _posts[i].author;
        if (author != null && author.id == followingId) {
          _posts[i] = _posts[i].copyWith(
            author: author.copyWith(isFollowed: isFollowing),
          );
        }
      }
      notifyListeners();
      return isFollowing;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<bool> updatePost({
    required int userId,
    required int postId,
    required String caption,
    String? imagePath,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    try {
      Map<String, dynamic> response;

      if (imageBytes != null || imagePath != null) {
        response = await _apiClient.upload(
          ApiConstants.updatePost,
          filePath: imagePath,
          fileBytes: imageBytes,
          fileName: imageName,
          fieldName: 'image',
          fields: {
            'post_id': postId.toString(),
            'user_id': userId.toString(),
            'caption': caption,
          },
        );
      } else {
        response = await _apiClient.post(
          ApiConstants.updatePost,
          body: {
            'post_id': postId,
            'user_id': userId,
            'caption': caption,
          },
        );
      }

      final index = _posts.indexWhere((p) => p.id == postId);
      if (index != -1 && response['post'] is Map) {
        final updatedData = response['post'] as Map<String, dynamic>;
        _posts[index] = _posts[index].copyWith(
          caption: updatedData['caption'] ?? caption,
          image: updatedData['image'] ?? _posts[index].image,
        );
        notifyListeners();
      }

      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> updatePostSlides({
    required int userId,
    required int postId,
    required String caption,
    required List<int?> orderedExistingOrNullIds,
    required Map<int, DraftSlideItem> newSlidesByFinalIndex,
    ValueChanged<String>? onProgress,
  }) async {
    _errorMessage = null;
    try {
      final total = orderedExistingOrNullIds.length;
      if (total < 1) {
        _errorMessage = 'Postingan harus memiliki minimal 1 slide.';
        notifyListeners();
        return false;
      }
      if (total > ApiConstants.maxPostSlides) {
        _errorMessage =
            'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.';
        notifyListeners();
        return false;
      }

      final existingKeepIds = orderedExistingOrNullIds
          .whereType<int>()
          .where((id) => id > 0)
          .toList();

      onProgress?.call('Menyimpan urutan slide...');
      await _apiClient.post(
        ApiConstants.updatePost,
        body: {
          'post_id': postId,
          'user_id': userId,
          'caption': caption,
          'keep_media_ids': existingKeepIds,
          'expect_new_slides': newSlidesByFinalIndex.length,
        },
      );

      final finalOrderedIds = List<int>.filled(total, 0);
      for (int i = 0; i < total; i++) {
        final existingId = orderedExistingOrNullIds[i];
        if (existingId != null && existingId > 0) {
          finalOrderedIds[i] = existingId;
        }
      }

      int uploadedCount = 0;
      final totalNew = newSlidesByFinalIndex.length;
      for (final entry in newSlidesByFinalIndex.entries) {
        uploadedCount++;
        onProgress?.call('Mengunggah slide baru $uploadedCount/$totalNew...');
        final res = await _apiClient.upload(
          ApiConstants.uploadPostSlide,
          filePath: entry.value.file.path,
          fileBytes: entry.value.bytes,
          fileName: entry.value.fileName,
          fieldName: 'media',
          fields: {
            'post_id': postId.toString(),
            'user_id': userId.toString(),
            'position': entry.key.toString(),
          },
        );
        final slideMap = res['slide'] is Map
            ? Map<String, dynamic>.from(res['slide'])
            : null;
        final newSlideId = int.tryParse(slideMap?['id']?.toString() ?? '') ?? 0;
        finalOrderedIds[entry.key] = newSlideId;
      }

      if (totalNew > 0) {
        final cleanIds = finalOrderedIds.where((id) => id > 0).toList();
        onProgress?.call('Menyelaraskan urutan akhir...');
        await _apiClient.post(
          ApiConstants.updatePost,
          body: {
            'post_id': postId,
            'user_id': userId,
            'caption': caption,
            'keep_media_ids': cleanIds,
            'expect_new_slides': 0,
          },
        );
      }

      await fetchPosts(currentUserId: userId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deletePost({
    required int userId,
    required int postId,
  }) async {
    try {
      await _apiClient.post(
        ApiConstants.deletePost,
        body: {
          'post_id': postId,
          'user_id': userId,
        },
      );

      _posts.removeWhere((p) => p.id == postId);
      _archivedPostIds.remove(postId);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> archivePost({
    required int userId,
    required int postId,
  }) async {
    _errorMessage = null;
    try {
      await _apiClient.post(
        ApiConstants.archivePost,
        body: {
          'post_id': postId,
          'user_id': userId,
        },
      );

      _posts.removeWhere((p) => p.id == postId);
      _archivedPostIds.add(postId);
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> restorePost({
    required int userId,
    required int postId,
  }) async {
    _errorMessage = null;
    try {
      await _apiClient.post(
        ApiConstants.restorePost,
        body: {
          'post_id': postId,
          'user_id': userId,
        },
      );

      _archivedPostIds.remove(postId);
      await fetchPosts(currentUserId: userId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<List<PostModel>> fetchArchivedPosts({required int userId}) async {
    final response = await _apiClient.get(
      '${ApiConstants.archivedPosts}?user_id=$userId',
    );
    if (response['data'] is List) {
      final list = response['data'] as List;
      return list
          .map((item) => PostModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return [];
  }

  void updateCommentCount(
    int postId,
    int newCount, {
    String? latestCommentText,
    String? latestCommentUser,
  }) {
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index != -1) {
      _posts[index] = _posts[index].copyWith(
        commentCount: newCount,
        latestCommentText: latestCommentText ?? _posts[index].latestCommentText,
        latestCommentUser: latestCommentUser ?? _posts[index].latestCommentUser,
      );
      notifyListeners();
    }
  }

  void updateAuthorInPosts(UserModel updatedUser) {
    final targetUserId = int.tryParse(updatedUser.id) ?? 0;
    if (targetUserId <= 0) return;

    bool changed = false;
    for (int i = 0; i < _posts.length; i++) {
      final author = _posts[i].author;
      if (author != null && author.id == targetUserId) {
        _posts[i] = _posts[i].copyWith(
          author: author.copyWith(
            username: updatedUser.username,
            name: updatedUser.name,
            avatar: updatedUser.avatar,
          ),
        );
        changed = true;
      }
    }
    for (int i = 0; i < _users.length; i++) {
      if (_users[i].id == updatedUser.id) {
        _users[i] = updatedUser;
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }
}
