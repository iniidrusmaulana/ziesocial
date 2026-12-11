import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/dm_model.dart';

class DmViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  DmViewModel(this._apiClient);

  List<DmConversationModel> _conversations = [];
  int _totalUnread = 0;
  bool _isLoadingConversations = false;
  String? _errorMessage;

  Timer? _badgeTimer;
  int? _pollingUserId;

  List<DmConversationModel> get conversations => _conversations;
  int get totalUnread => _totalUnread;
  bool get isLoadingConversations => _isLoadingConversations;
  String? get errorMessage => _errorMessage;

  void startUnreadPolling(int userId) {
    if (userId <= 0) {
      stopUnreadPolling();
      return;
    }
    if (_pollingUserId == userId && _badgeTimer != null) return;
    stopUnreadPolling();
    _pollingUserId = userId;
    fetchUnreadCount(userId);
    _badgeTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      fetchUnreadCount(userId);
    });
  }

  void stopUnreadPolling() {
    _badgeTimer?.cancel();
    _badgeTimer = null;
    _pollingUserId = null;
  }

  void clear() {
    stopUnreadPolling();
    _conversations = [];
    _totalUnread = 0;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    stopUnreadPolling();
    super.dispose();
  }

  Future<void> fetchUnreadCount(int userId) async {
    if (userId <= 0) return;
    try {
      final res = await _apiClient.get(
        '${ApiConstants.dmUnreadCount}?user_id=$userId',
      );
      final count = int.tryParse(res['unread_count']?.toString() ?? '') ?? 0;
      if (count != _totalUnread) {
        _totalUnread = count;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> fetchConversations(int userId, {bool silent = false}) async {
    if (userId <= 0) return;
    if (!silent) {
      _isLoadingConversations = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      final res = await _apiClient.get(
        '${ApiConstants.dmConversations}?user_id=$userId',
      );
      if (res['data'] is List) {
        _conversations = (res['data'] as List)
            .map(
              (e) =>
                  DmConversationModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
      }
      _totalUnread = int.tryParse(res['total_unread']?.toString() ?? '') ??
          _conversations.fold(0, (sum, c) => sum + c.unreadCount);
      _errorMessage = null;
    } catch (e) {
      if (!silent) {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      }
    } finally {
      if (!silent) {
        _isLoadingConversations = false;
      }
      notifyListeners();
    }
  }

  Future<DmConversationModel?> startConversation({
    required int userId,
    required int otherUserId,
  }) async {
    _errorMessage = null;
    try {
      final res = await _apiClient.post(
        ApiConstants.dmStart,
        body: {
          'user_id': userId,
          'other_user_id': otherUserId,
        },
      );
      if (res['conversation'] is Map) {
        final conv = DmConversationModel.fromJson(
          Map<String, dynamic>.from(res['conversation']),
        );
        final idx = _conversations.indexWhere((c) => c.id == conv.id);
        if (idx == -1) {
          _conversations.insert(0, conv);
          notifyListeners();
        }
        return conv;
      }
      return null;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<({List<DmMessageModel> messages, bool hasMore})> fetchMessages({
    required int conversationId,
    required int userId,
    int? afterId,
    int? beforeId,
    int limit = 40,
  }) async {
    String url =
        '${ApiConstants.dmMessages}?conversation_id=$conversationId&user_id=$userId&limit=$limit';
    if (afterId != null && afterId > 0) {
      url = '$url&after_id=$afterId';
    } else if (beforeId != null && beforeId > 0) {
      url = '$url&before_id=$beforeId';
    }

    final res = await _apiClient.get(url);
    final list = (res['data'] is List)
        ? (res['data'] as List)
            .map((e) => DmMessageModel.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <DmMessageModel>[];
    return (messages: list, hasMore: res['has_more'] == true);
  }

  Future<DmMessageModel?> sendMessage({
    required int conversationId,
    required int senderId,
    String body = '',
    String? imagePath,
    Uint8List? imageBytes,
    String? imageName,
  }) async {
    _errorMessage = null;
    try {
      Map<String, dynamic> res;
      if (imageBytes != null || (imagePath != null && imagePath.isNotEmpty)) {
        res = await _apiClient.upload(
          ApiConstants.dmSend,
          filePath: imagePath,
          fileBytes: imageBytes,
          fileName: imageName ?? 'dm_image.jpg',
          fieldName: 'media',
          fields: {
            'conversation_id': conversationId.toString(),
            'sender_id': senderId.toString(),
            'body': body.trim(),
          },
        );
      } else {
        res = await _apiClient.post(
          ApiConstants.dmSend,
          body: {
            'conversation_id': conversationId,
            'sender_id': senderId,
            'body': body.trim(),
          },
        );
      }

      if (res['message'] is Map) {
        return DmMessageModel.fromJson(
          Map<String, dynamic>.from(res['message']),
        );
      }
      return null;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<void> markConversationRead({
    required int conversationId,
    required int userId,
  }) async {
    try {
      await _apiClient.post(
        ApiConstants.dmMarkRead,
        body: {
          'conversation_id': conversationId,
          'user_id': userId,
        },
      );
      final idx = _conversations.indexWhere((c) => c.id == conversationId);
      if (idx != -1 && _conversations[idx].unreadCount > 0) {
        final removed = _conversations[idx].unreadCount;
        _conversations[idx] = _conversations[idx].copyWith(unreadCount: 0);
        _totalUnread = (_totalUnread - removed).clamp(0, 999999);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> unsendMessage({
    required int messageId,
    required int userId,
  }) async {
    _errorMessage = null;
    try {
      await _apiClient.post(
        ApiConstants.dmUnsend,
        body: {
          'message_id': messageId,
          'user_id': userId,
        },
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }
}
