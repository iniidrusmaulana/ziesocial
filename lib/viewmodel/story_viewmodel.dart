import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/story_model.dart';

class StoryViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  StoryViewModel(this._apiClient);

  List<StoryGroupModel> _storyGroups = [];
  bool _isLoading = false;
  bool _isUploading = false;
  String? _errorMessage;

  List<StoryGroupModel> get storyGroups => _storyGroups;
  bool get isLoading => _isLoading;
  bool get isUploading => _isUploading;
  String? get errorMessage => _errorMessage;

  StoryGroupModel? ownStoryGroup(int? currentUserId) {
    if (currentUserId == null || currentUserId <= 0) return null;
    for (final group in _storyGroups) {
      if (group.user.id == currentUserId && group.stories.isNotEmpty) {
        return group;
      }
    }
    return null;
  }

  List<StoryGroupModel> otherStoryGroups(int? currentUserId) {
    return _storyGroups
        .where(
          (g) =>
              g.stories.isNotEmpty &&
              (currentUserId == null || g.user.id != currentUserId),
        )
        .toList();
  }

  StoryGroupModel? groupForUser(int userId) {
    for (final group in _storyGroups) {
      if (group.user.id == userId && group.stories.isNotEmpty) {
        return group;
      }
    }
    return null;
  }

  Future<StoryGroupModel?> fetchUserActiveStories({
    required int userId,
    int? currentUserId,
  }) async {
    try {
      String url = '${ApiConstants.readStories}?user_id=$userId';
      if (currentUserId != null && currentUserId > 0) {
        url = '$url&current_user_id=$currentUserId';
      }
      final response = await _apiClient.get(url);
      if (response['data'] is List) {
        final list = response['data'] as List;
        if (list.isNotEmpty) {
          return StoryGroupModel.fromJson(
            Map<String, dynamic>.from(list.first),
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> fetchActiveStories({int? currentUserId}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String url = ApiConstants.readStories;
      if (currentUserId != null && currentUserId > 0) {
        url = '$url?current_user_id=$currentUserId';
      }

      final response = await _apiClient.get(url);
      if (response['data'] is List) {
        final list = response['data'] as List;
        _storyGroups = list
            .map(
              (item) =>
                  StoryGroupModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((g) => g.stories.isNotEmpty)
            .toList();
      } else {
        _storyGroups = [];
      }
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createStory({
    required int userId,
    String? filePath,
    Uint8List? fileBytes,
    required String fileName,
    String caption = '',
  }) async {
    _isUploading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiClient.upload(
        ApiConstants.createStory,
        filePath: filePath,
        fileBytes: fileBytes,
        fileName: fileName,
        fieldName: 'media',
        fields: {
          'user_id': userId.toString(),
          'caption': caption.trim(),
        },
      );

      await fetchActiveStories(currentUserId: userId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isUploading = false;
      notifyListeners();
    }
  }

  Future<void> markStoryViewed({
    required int storyId,
    int? viewerId,
  }) async {
    if (storyId <= 0) return;

    bool changed = false;
    _storyGroups = _storyGroups.map((group) {
      final updatedStories = group.stories.map((story) {
        if (story.id == storyId && !story.isViewed) {
          changed = true;
          return story.copyWith(isViewed: true);
        }
        return story;
      }).toList();
      return group.copyWith(stories: updatedStories);
    }).toList();

    if (changed) {
      notifyListeners();
    }

    if (viewerId == null || viewerId <= 0) return;

    try {
      await _apiClient.post(
        ApiConstants.viewStory,
        body: {
          'story_id': storyId,
          'viewer_id': viewerId,
        },
      );
    } catch (_) {}
  }

  Future<bool> archiveStory({
    required int storyId,
    required int userId,
  }) async {
    _errorMessage = null;
    try {
      await _apiClient.post(
        ApiConstants.archiveStory,
        body: {
          'story_id': storyId,
          'user_id': userId,
        },
      );
      _removeStoryLocally(storyId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteStory({
    required int storyId,
    required int userId,
  }) async {
    _errorMessage = null;
    try {
      await _apiClient.post(
        ApiConstants.deleteStory,
        body: {
          'story_id': storyId,
          'user_id': userId,
        },
      );
      _removeStoryLocally(storyId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<List<StoryViewerModel>> fetchStoryViewers({
    required int storyId,
    required int userId,
  }) async {
    final response = await _apiClient.get(
      '${ApiConstants.storyViewers}?story_id=$storyId&user_id=$userId',
    );
    final viewers = (response['data'] is List)
        ? (response['data'] as List)
            .map(
              (item) =>
                  StoryViewerModel.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList()
        : <StoryViewerModel>[];

    final count =
        int.tryParse(response['view_count']?.toString() ?? '') ?? viewers.length;
    bool updated = false;
    _storyGroups = _storyGroups.map((group) {
      final nextStories = group.stories.map((s) {
        if (s.id == storyId && s.viewCount != count) {
          updated = true;
          return s.copyWith(viewCount: count);
        }
        return s;
      }).toList();
      return group.copyWith(stories: nextStories);
    }).toList();
    if (updated) {
      notifyListeners();
    }

    return viewers;
  }

  Future<List<StoryModel>> fetchArchivedStories({required int userId}) async {
    final response = await _apiClient.get(
      '${ApiConstants.archivedStories}?user_id=$userId',
    );
    if (response['data'] is List) {
      final list = response['data'] as List;
      return list
          .map((item) => StoryModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    return [];
  }

  Future<bool> restoreStory({
    required int storyId,
    required int userId,
  }) async {
    _errorMessage = null;
    try {
      await _apiClient.post(
        ApiConstants.restoreStory,
        body: {
          'story_id': storyId,
          'user_id': userId,
        },
      );
      await fetchActiveStories(currentUserId: userId);
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void _removeStoryLocally(int storyId) {
    _storyGroups = _storyGroups
        .map(
          (g) => g.copyWith(
            stories: g.stories.where((s) => s.id != storyId).toList(),
          ),
        )
        .where((g) => g.stories.isNotEmpty)
        .toList();
    notifyListeners();
  }
}
