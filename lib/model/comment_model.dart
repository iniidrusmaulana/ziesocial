import 'package:ziesocial/model/post_model.dart';

class CommentModel {
  final int id;
  final int userId;
  final int postId;
  final int? parentId;
  final int? replyToUserId;
  final String? replyToUsername;
  final String text;
  final String createDate;
  final int likeCount;
  final bool likedByMe;
  final bool isCreator;
  final int replyCount;
  final List<CommentModel> previewReplies;
  final AuthorModel? author;

  CommentModel({
    required this.id,
    required this.userId,
    required this.postId,
    this.parentId,
    this.replyToUserId,
    this.replyToUsername,
    required this.text,
    required this.createDate,
    this.likeCount = 0,
    this.likedByMe = false,
    this.isCreator = false,
    this.replyCount = 0,
    this.previewReplies = const [],
    this.author,
  });

  bool get isReply => parentId != null && parentId! > 0;

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    final rawPreviews = json['preview_replies'] as List? ?? const [];
    return CommentModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      userId: int.tryParse(json['user_id']?.toString() ?? '') ?? 0,
      postId: int.tryParse(json['post_id']?.toString() ?? '') ?? 0,
      parentId: json['parent_id'] != null
          ? int.tryParse(json['parent_id'].toString())
          : null,
      replyToUserId: json['reply_to_user_id'] != null
          ? int.tryParse(json['reply_to_user_id'].toString())
          : null,
      replyToUsername: json['reply_to_username']?.toString(),
      text: json['text']?.toString() ?? '',
      createDate: json['create_date']?.toString() ?? '',
      likeCount: int.tryParse(json['like_count']?.toString() ?? '') ?? 0,
      likedByMe: json['liked_by_me'] == true || json['liked_by_me'] == 1,
      isCreator: json['is_creator'] == true || json['is_creator'] == 1,
      replyCount: int.tryParse(json['reply_count']?.toString() ?? '') ?? 0,
      previewReplies: rawPreviews
          .map(
            (item) => CommentModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
      author: json['author'] != null
          ? AuthorModel.fromJson(Map<String, dynamic>.from(json['author']))
          : null,
    );
  }

  CommentModel copyWith({
    int? id,
    int? userId,
    int? postId,
    int? parentId,
    int? replyToUserId,
    String? replyToUsername,
    String? text,
    String? createDate,
    int? likeCount,
    bool? likedByMe,
    bool? isCreator,
    int? replyCount,
    List<CommentModel>? previewReplies,
    AuthorModel? author,
  }) {
    return CommentModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      postId: postId ?? this.postId,
      parentId: parentId ?? this.parentId,
      replyToUserId: replyToUserId ?? this.replyToUserId,
      replyToUsername: replyToUsername ?? this.replyToUsername,
      text: text ?? this.text,
      createDate: createDate ?? this.createDate,
      likeCount: likeCount ?? this.likeCount,
      likedByMe: likedByMe ?? this.likedByMe,
      isCreator: isCreator ?? this.isCreator,
      replyCount: replyCount ?? this.replyCount,
      previewReplies: previewReplies ?? this.previewReplies,
      author: author ?? this.author,
    );
  }
}
