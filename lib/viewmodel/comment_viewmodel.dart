import 'package:flutter/foundation.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/comment_model.dart';

class CommentViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  CommentViewModel(this._apiClient);

  List<CommentModel> _comments = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<CommentModel> get comments => _comments;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<void> fetchComments(int postId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.get('${ApiConstants.readComments}?post_id=$postId');

      if (response['data'] is List) {
        final list = response['data'] as List;
        _comments = list
            .map((item) => CommentModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      } else {
        _comments = [];
      }
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Tambah Komentar (Fitur 7)
  Future<int?> addComment({
    required int userId,
    required int postId,
    required String text,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.post(
        ApiConstants.createComment,
        body: {
          'user_id': userId,
          'post_id': postId,
          'text': text,
        },
      );

      if (response['comment'] is Map) {
        final newComment = CommentModel.fromJson(
          Map<String, dynamic>.from(response['comment']),
        );
        _comments.add(newComment);
      }

      final int? newCount = int.tryParse(response['comment_count']?.toString() ?? '');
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

  // Hapus Komentar (Fitur 10)
  Future<int?> deleteComment({
    required int userId,
    required int commentId,
    required int postId,
  }) async {
    try {
      final response = await _apiClient.post(
        ApiConstants.deleteComment,
        body: {
          'user_id': userId,
          'comment_id': commentId,
        },
      );

      _comments.removeWhere((c) => c.id == commentId);
      final int? newCount = int.tryParse(response['comment_count']?.toString() ?? '');
      notifyListeners();
      return newCount;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }
}
