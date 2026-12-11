import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/highlight_model.dart';
import 'package:ziesocial/model/story_model.dart';

class HighlightViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  HighlightViewModel(this._apiClient);

  bool _isBusy = false;
  String? _errorMessage;

  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  Future<List<HighlightModel>> fetchUserHighlights(int userId) async {
    final res = await _apiClient.get(
      '${ApiConstants.highlightsRead}?user_id=$userId',
    );
    if (res['data'] is List) {
      return (res['data'] as List)
          .map((e) => HighlightModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }

  Future<HighlightModel?> fetchHighlightDetail(int highlightId) async {
    try {
      final res = await _apiClient.get(
        '${ApiConstants.highlightsRead}?highlight_id=$highlightId',
      );
      if (res['highlight'] is Map) {
        return HighlightModel.fromJson(
          Map<String, dynamic>.from(res['highlight']),
        );
      }
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    }
    return null;
  }

  /// Mengambil semua story milik sendiri (aktif + arsip) untuk dipilih ke Sorotan
  Future<List<StoryModel>> fetchSelectableStories(int userId) async {
    final results = await Future.wait([
      _apiClient.get(
        '${ApiConstants.readStories}?user_id=$userId&current_user_id=$userId',
      ),
      _apiClient.get('${ApiConstants.archivedStories}?user_id=$userId'),
    ]);

    final mapById = <int, StoryModel>{};
    final activeRes = results[0];
    if (activeRes['data'] is List) {
      for (final g in activeRes['data'] as List) {
        final group = StoryGroupModel.fromJson(Map<String, dynamic>.from(g));
        for (final s in group.stories) {
          mapById[s.id] = s;
        }
      }
    }

    final archivedRes = results[1];
    if (archivedRes['data'] is List) {
      for (final item in archivedRes['data'] as List) {
        final s = StoryModel.fromJson(Map<String, dynamic>.from(item));
        mapById.putIfAbsent(s.id, () => s);
      }
    }

    final list = mapById.values.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<HighlightModel?> createHighlight({
    required int userId,
    required String title,
    required List<int> storyIds,
    String? coverUrl,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final res = await _apiClient.post(
        ApiConstants.highlightsCreate,
        body: {
          'user_id': userId,
          'title': title.trim(),
          'story_ids': storyIds,
          if (coverUrl != null && coverUrl.isNotEmpty) 'cover_url': coverUrl,
        },
      );
      if (res['highlight'] is Map) {
        return HighlightModel.fromJson(
          Map<String, dynamic>.from(res['highlight']),
        );
      }
      return null;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> updateHighlight({
    required int highlightId,
    required int userId,
    String? title,
    String? coverUrl,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _apiClient.post(
        ApiConstants.highlightsUpdate,
        body: {
          'highlight_id': highlightId,
          'user_id': userId,
          if (title != null) 'title': title.trim(),
          'cover_url': ?coverUrl,
        },
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> addStoriesToHighlight({
    required int highlightId,
    required int userId,
    required List<int> storyIds,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _apiClient.post(
        ApiConstants.highlightsAddItem,
        body: {
          'highlight_id': highlightId,
          'user_id': userId,
          'story_ids': storyIds,
        },
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> removeItem({
    required int itemId,
    required int userId,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _apiClient.post(
        ApiConstants.highlightsRemoveItem,
        body: {
          'item_id': itemId,
          'user_id': userId,
        },
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> deleteHighlight({
    required int highlightId,
    required int userId,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _apiClient.post(
        ApiConstants.highlightsDelete,
        body: {
          'highlight_id': highlightId,
          'user_id': userId,
        },
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
