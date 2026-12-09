import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/user_model.dart';

class PostViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  PostViewModel(this._apiClient);

  List<PostModel> _posts = [];
  List<UserModel> _users = [];
  final Set<int> _bookmarkedPostIds = {};
  bool _isLoading = false;
  String? _errorMessage;

  List<PostModel> get posts => _posts;
  List<UserModel> get users => _users;
  Set<int> get bookmarkedPostIds => _bookmarkedPostIds;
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

  // Toggle Like / Unlike (Fitur 5 & 9)
  Future<bool> toggleLike({
    required int userId,
    required int postId,
  }) async {
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index == -1) return false;

    final currentPost = _posts[index];
    final bool originalLiked = currentPost.isLiked;
    final int originalCount = currentPost.likeCount;

    // Optimistic UI update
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
      // Revert optimistic update jika gagal
      _posts[index] = currentPost.copyWith(
        isLiked: originalLiked,
        likeCount: originalCount,
      );
      notifyListeners();
      return false;
    }
  }

  // Toggle Follow / Unfollow dari PostCard atau Feed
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

  // Edit Postingan (Fitur 6)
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

  // Hapus Postingan (Fitur 8)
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
