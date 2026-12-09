import 'package:ziesocial/model/post_model.dart';

class CommentModel {
  final int id;
  final int userId;
  final int postId;
  final String text;
  final String createDate;
  final AuthorModel? author;

  CommentModel({
    required this.id,
    required this.userId,
    required this.postId,
    required this.text,
    required this.createDate,
    this.author,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      userId: int.tryParse(json['user_id']?.toString() ?? '') ?? 0,
      postId: int.tryParse(json['post_id']?.toString() ?? '') ?? 0,
      text: json['text'] ?? '',
      createDate: json['create_date'] ?? '',
      author: json['author'] != null
          ? AuthorModel.fromJson(Map<String, dynamic>.from(json['author']))
          : null,
    );
  }
}
