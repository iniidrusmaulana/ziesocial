import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/comment_model.dart';

class CommentViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  CommentViewModel(this._apiClient);

  List<CommentModel> _comments = [];
  final Map<int, List<CommentModel>> _loadedReplies = {};
  final Map<int, bool> _expandedParents = {};
  final Map<int, bool> _loadingReplies = {};
  final Map<int, int> _replyPage = {};
  final Map<int, bool> _hasMoreReplies = {};
  String _sortBy = 'newest';
  int _totalCommentCount = 0;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<CommentModel> get comments => _comments;
  String get sortBy => _sortBy;
  int get totalCommentCount => _totalCommentCount;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  bool isRepliesExpanded(int parentId) => _expandedParents[parentId] == true;
  bool isLoadingReplies(int parentId) => _loadingReplies[parentId] == true;
  bool hasMoreReplies(int parentId) => _hasMoreReplies[parentId] == true;

  List<CommentModel> visibleRepliesFor(CommentModel parent) {
    if (_expandedParents[parent.id] == true) {
      return _loadedReplies[parent.id] ?? parent.previewReplies;
    }
    return parent.previewReplies;
  }

  int hiddenReplyCountFor(CommentModel parent) {
    final visible = visibleRepliesFor(parent).length;
    return (parent.replyCount - visible).clamp(0, 999999);
  }

  Future<void> fetchComments(
    int postId, {
    int? currentUserId,
    String? sort,
  }) async {
    if (sort != null) {
      _sortBy = sort;
    }
    _isLoading = true;
    _errorMessage = null;
    _loadedReplies.clear();
    _expandedParents.clear();
    _loadingReplies.clear();
    _replyPage.clear();
    _hasMoreReplies.clear();
    notifyListeners();

    try {
      String url = '${ApiConstants.readComments}?post_id=$postId&sort=$_sortBy';
      if (currentUserId != null && currentUserId > 0) {
        url = '$url&current_user_id=$currentUserId';
      }
      final response = await _apiClient.get(url);

      if (response['data'] is List) {
        final list = response['data'] as List;
        _comments = list
            .map(
              (item) => CommentModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList();
      } else {
        _comments = [];
      }

      _totalCommentCount =
          int.tryParse(response['total_comment_count']?.toString() ?? '') ??
              _comments.length;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadReplies(
    int parentId, {
    int? currentUserId,
    bool loadMore = false,
  }) async {
    if (_loadingReplies[parentId] == true) return;

    final nextPage = loadMore ? ((_replyPage[parentId] ?? 1) + 1) : 1;
    _loadingReplies[parentId] = true;
    notifyListeners();

    try {
      String url =
          '${ApiConstants.readCommentReplies}?parent_id=$parentId&page=$nextPage&limit=10';
      if (currentUserId != null && currentUserId > 0) {
        url = '$url&current_user_id=$currentUserId';
      }
      final response = await _apiClient.get(url);

      final fetched = (response['data'] is List)
          ? (response['data'] as List)
              .map(
                (item) =>
                    CommentModel.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
          : <CommentModel>[];

      if (loadMore && _loadedReplies[parentId] != null) {
        final existing = List<CommentModel>.from(_loadedReplies[parentId]!);
        final existingIds = existing.map((e) => e.id).toSet();
        for (final r in fetched) {
          if (!existingIds.contains(r.id)) {
            existing.add(r);
          }
        }
        _loadedReplies[parentId] = existing;
      } else {
        _loadedReplies[parentId] = fetched;
      }

      final totalReplies =
          int.tryParse(response['total_replies']?.toString() ?? '');
      if (totalReplies != null) {
        final idx = _comments.indexWhere((c) => c.id == parentId);
        if (idx != -1) {
          _comments[idx] = _comments[idx].copyWith(replyCount: totalReplies);
        }
      }

      _replyPage[parentId] = nextPage;
      _hasMoreReplies[parentId] = response['has_more'] == true;
      _expandedParents[parentId] = true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _loadingReplies[parentId] = false;
      notifyListeners();
    }
  }

  void collapseReplies(int parentId) {
    _expandedParents[parentId] = false;
    notifyListeners();
  }

  Future<int?> addComment({
    required int userId,
    required int postId,
    required String text,
    int? parentId,
    int? replyToUserId,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'user_id': userId,
        'post_id': postId,
        'text': text,
      };
      if (parentId != null && parentId > 0) {
        body['parent_id'] = parentId;
      }
      if (replyToUserId != null && replyToUserId > 0) {
        body['reply_to_user_id'] = replyToUserId;
      }

      final response = await _apiClient.post(
        ApiConstants.createComment,
        body: body,
      );

      if (response['comment'] is Map) {
        final newComment = CommentModel.fromJson(
          Map<String, dynamic>.from(response['comment']),
        );

        final effectiveParentId = newComment.parentId;
        if (effectiveParentId != null && effectiveParentId > 0) {
          final parentIdx =
              _comments.indexWhere((c) => c.id == effectiveParentId);
          if (parentIdx != -1) {
            final parent = _comments[parentIdx];
            final updatedPreviews = List<CommentModel>.from(
              parent.previewReplies,
            );
            if (!updatedPreviews.any((r) => r.id == newComment.id)) {
              updatedPreviews.add(newComment);
            }
            _comments[parentIdx] = parent.copyWith(
              replyCount: parent.replyCount + 1,
              previewReplies: updatedPreviews,
            );
          }

          if (_loadedReplies.containsKey(effectiveParentId)) {
            final loaded = List<CommentModel>.from(
              _loadedReplies[effectiveParentId]!,
            );
            if (!loaded.any((r) => r.id == newComment.id)) {
              loaded.add(newComment);
            }
            _loadedReplies[effectiveParentId] = loaded;
          }
        } else {
          _comments.insert(0, newComment);
        }
      }

      final int? newCount =
          int.tryParse(response['comment_count']?.toString() ?? '');
      if (newCount != null) {
        _totalCommentCount = newCount;
      }
      notifyListeners();
      return newCount;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> toggleLike({
    required int userId,
    required int commentId,
  }) async {
    CommentModel? before;
    void applyLike(bool liked, int count) {
      for (int i = 0; i < _comments.length; i++) {
        if (_comments[i].id == commentId) {
          before ??= _comments[i];
          _comments[i] = _comments[i].copyWith(
            likedByMe: liked,
            likeCount: count,
          );
        }
        final previews = _comments[i].previewReplies;
        final pIdx = previews.indexWhere((r) => r.id == commentId);
        if (pIdx != -1) {
          before ??= previews[pIdx];
          final updated = List<CommentModel>.from(previews);
          updated[pIdx] = updated[pIdx].copyWith(
            likedByMe: liked,
            likeCount: count,
          );
          _comments[i] = _comments[i].copyWith(previewReplies: updated);
        }
      }
      for (final entry in _loadedReplies.entries) {
        final idx = entry.value.indexWhere((r) => r.id == commentId);
        if (idx != -1) {
          before ??= entry.value[idx];
          final updated = List<CommentModel>.from(entry.value);
          updated[idx] = updated[idx].copyWith(
            likedByMe: liked,
            likeCount: count,
          );
          _loadedReplies[entry.key] = updated;
        }
      }
    }

    // Find current state
    for (final c in _comments) {
      if (c.id == commentId) {
        before = c;
        break;
      }
      for (final r in c.previewReplies) {
        if (r.id == commentId) {
          before = r;
          break;
        }
      }
    }
    if (before == null) {
      for (final list in _loadedReplies.values) {
        for (final r in list) {
          if (r.id == commentId) {
            before = r;
            break;
          }
        }
      }
    }

    final target = before;
    if (target == null) return false;
    final origLiked = target.likedByMe;
    final origCount = target.likeCount;
    final optimisticLiked = !origLiked;
    final optimisticCount = optimisticLiked
        ? origCount + 1
        : (origCount - 1).clamp(0, 999999);

    applyLike(optimisticLiked, optimisticCount);
    notifyListeners();

    try {
      final response = await _apiClient.post(
        ApiConstants.toggleCommentLike,
        body: {
          'comment_id': commentId,
          'user_id': userId,
        },
      );

      final serverLiked = response['liked_by_me'] == true;
      final serverCount =
          int.tryParse(response['like_count']?.toString() ?? '') ??
              optimisticCount;
      applyLike(serverLiked, serverCount);
      notifyListeners();
      return true;
    } catch (e) {
      applyLike(origLiked, origCount);
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<int?> deleteComment({
    required int userId,
    required int commentId,
    required int postId,
    int? parentId,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.deleteComment,
        body: {
          'user_id': userId,
          'comment_id': commentId,
        },
      );

      if (parentId != null && parentId > 0) {
        final idx = _comments.indexWhere((c) => c.id == parentId);
        if (idx != -1) {
          final parent = _comments[idx];
          _comments[idx] = parent.copyWith(
            replyCount: (parent.replyCount - 1).clamp(0, 999999),
            previewReplies: parent.previewReplies
                .where((r) => r.id != commentId)
                .toList(),
          );
        }
        if (_loadedReplies.containsKey(parentId)) {
          _loadedReplies[parentId] = _loadedReplies[parentId]!
              .where((r) => r.id != commentId)
              .toList();
        }
      } else {
        _comments.removeWhere((c) => c.id == commentId);
        _loadedReplies.remove(commentId);
        _expandedParents.remove(commentId);
        _loadingReplies.remove(commentId);
        _replyPage.remove(commentId);
        _hasMoreReplies.remove(commentId);
      }

      final int? newCount =
          int.tryParse(response['comment_count']?.toString() ?? '');
      if (newCount != null) {
        _totalCommentCount = newCount;
      }
      notifyListeners();
      return newCount;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }
}
