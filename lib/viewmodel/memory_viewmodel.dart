import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/core/session_storage.dart';
import 'package:ziesocial/model/memory_model.dart';

class MemoryViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  MemoryViewModel(this._apiClient);

  List<MemoryYearGroupModel> _groups = [];
  String _todayKey = '';
  bool _isLoading = false;
  bool _isSharing = false;
  bool _isDismissedToday = false;
  String? _errorMessage;

  List<MemoryYearGroupModel> get groups => _groups;
  List<MemoryItemModel> get allItems =>
      _groups.expand((g) => g.items).toList();
  bool get hasMemories => allItems.isNotEmpty;
  bool get isLoading => _isLoading;
  bool get isSharing => _isSharing;
  bool get isDismissedToday => _isDismissedToday;
  bool get shouldShowHomeCard => hasMemories && !_isDismissedToday;
  String? get errorMessage => _errorMessage;

  String _dismissStorageKey(int userId) =>
      'ziesocial_memories_dismissed_$userId';

  String _localTodayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  void clear() {
    _groups = [];
    _todayKey = '';
    _isDismissedToday = false;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> fetchTodayMemories({required int userId}) async {
    if (userId <= 0) {
      clear();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.get(
        '${ApiConstants.todayMemories}?user_id=$userId',
      );
      _todayKey = response['today']?.toString() ?? _localTodayKey();
      final savedDismissedDate =
          SessionStorage.readValue(_dismissStorageKey(userId));
      _isDismissedToday = savedDismissedDate == _todayKey;

      if (response['groups'] is List) {
        final rawGroups = response['groups'] as List;
        _groups = rawGroups
            .map(
              (g) => MemoryYearGroupModel.fromJson(
                Map<String, dynamic>.from(g),
              ),
            )
            .where((g) => g.items.isNotEmpty)
            .toList();
      } else {
        _groups = [];
      }
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void dismissForToday(int userId) {
    final key = _todayKey.isNotEmpty ? _todayKey : _localTodayKey();
    SessionStorage.writeValue(_dismissStorageKey(userId), key);
    _isDismissedToday = true;
    notifyListeners();
  }

  Future<bool> shareMemory({
    required int userId,
    required MemoryItemModel item,
    required String target, // 'story' or 'feed'
  }) async {
    _isSharing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _apiClient.post(
        ApiConstants.shareMemory,
        body: {
          'user_id': userId,
          'item_type': item.itemType,
          'item_id': item.id,
          'target': target,
        },
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isSharing = false;
      notifyListeners();
    }
  }
}
