import 'package:ziesocial/core/constants.dart';

class AuthorModel {
  final int id;
  final String username;
  final String name;
  final String? avatar;
  final bool isFollowed;

  AuthorModel({
    required this.id,
    required this.username,
    required this.name,
    this.avatar,
    this.isFollowed = false,
  });

  factory AuthorModel.fromJson(Map<String, dynamic> json) {
    return AuthorModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      username: json['username'] ?? '',
      name: json['name'] ?? '',
      avatar: json['avatar'],
      isFollowed: json['is_followed'] == true || json['is_followed'] == 1,
    );
  }

  String get fullAvatarUrl => ApiConstants.getImageUrl(avatar);

  AuthorModel copyWith({
    int? id,
    String? username,
    String? name,
    String? avatar,
    bool? isFollowed,
  }) {
    return AuthorModel(
      id: id ?? this.id,
      username: username ?? this.username,
      name: name ?? this.name,
      avatar: avatar ?? this.avatar,
      isFollowed: isFollowed ?? this.isFollowed,
    );
  }
}

class PostModel {
  final int id;
  final String caption;
  final String image;
  final String createDate;
  final String updatedDate;
  final AuthorModel? author;
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final String? latestCommentText;
  final String? latestCommentUser;

  PostModel({
    required this.id,
    required this.caption,
    required this.image,
    required this.createDate,
    required this.updatedDate,
    this.author,
    required this.likeCount,
    required this.commentCount,
    this.isLiked = false,
    this.latestCommentText,
    this.latestCommentUser,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    return PostModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      caption: json['caption'] ?? '',
      image: json['image'] ?? '',
      createDate: json['create_date'] ?? '',
      updatedDate: json['updated_date'] ?? '',
      author: json['author'] != null
          ? AuthorModel.fromJson(Map<String, dynamic>.from(json['author']))
          : null,
      likeCount: int.tryParse(json['like_count']?.toString() ?? '') ?? 0,
      commentCount: int.tryParse(json['comment_count']?.toString() ?? '') ?? 0,
      isLiked: json['is_liked'] == true || json['is_liked'] == 1,
      latestCommentText: json['latest_comment_text']?.toString(),
      latestCommentUser: json['latest_comment_user']?.toString(),
    );
  }

  String get fullImageUrl => ApiConstants.getImageUrl(image);

  PostModel copyWith({
    int? id,
    String? caption,
    String? image,
    String? createDate,
    String? updatedDate,
    AuthorModel? author,
    int? likeCount,
    int? commentCount,
    bool? isLiked,
    String? latestCommentText,
    String? latestCommentUser,
  }) {
    return PostModel(
      id: id ?? this.id,
      caption: caption ?? this.caption,
      image: image ?? this.image,
      createDate: createDate ?? this.createDate,
      updatedDate: updatedDate ?? this.updatedDate,
      author: author ?? this.author,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      latestCommentText: latestCommentText ?? this.latestCommentText,
      latestCommentUser: latestCommentUser ?? this.latestCommentUser,
    );
  }
}
