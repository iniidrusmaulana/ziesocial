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

class PostMediaModel {
  final int id;
  final String mediaUrl;
  final String mediaType;
  final int position;

  PostMediaModel({
    required this.id,
    required this.mediaUrl,
    this.mediaType = 'image',
    this.position = 0,
  });

  factory PostMediaModel.fromJson(Map<String, dynamic> json) {
    return PostMediaModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      mediaUrl: json['media_url']?.toString() ?? '',
      mediaType: json['media_type']?.toString() ?? 'image',
      position: int.tryParse(json['position']?.toString() ?? '') ?? 0,
    );
  }

  bool get isVideo => mediaType.toLowerCase() == 'video';
  String get fullUrl =>
      ApiConstants.getMediaUrl(mediaUrl, mediaType: mediaType);
}

class PostModel {
  final int id;
  final String caption;
  final String image;
  final String mediaType;
  final String createDate;
  final String updatedDate;
  final bool isArchived;
  final String? archivedAt;
  final int slideCount;
  final List<PostMediaModel> media;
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
    this.mediaType = 'image',
    required this.createDate,
    required this.updatedDate,
    this.isArchived = false,
    this.archivedAt,
    this.slideCount = 1,
    this.media = const [],
    this.author,
    required this.likeCount,
    required this.commentCount,
    this.isLiked = false,
    this.latestCommentText,
    this.latestCommentUser,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    final imageStr = json['image']?.toString() ?? '';
    final typeStr = json['media_type']?.toString() ?? 'image';
    final rawMedia = json['media'] as List? ?? const [];
    final parsedMedia = rawMedia
        .map(
          (item) => PostMediaModel.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((m) => m.mediaUrl.isNotEmpty)
        .toList();
    if (parsedMedia.isEmpty && imageStr.isNotEmpty) {
      parsedMedia.add(
        PostMediaModel(
          id: 0,
          mediaUrl: imageStr,
          mediaType: typeStr,
          position: 0,
        ),
      );
    }

    final parsedSlideCount =
        int.tryParse(json['slide_count']?.toString() ?? '');
    return PostModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      caption: json['caption'] ?? '',
      image: imageStr,
      mediaType: typeStr,
      createDate: json['create_date'] ?? '',
      updatedDate: json['updated_date'] ?? '',
      isArchived: json['is_archived'] == true || json['is_archived'] == 1,
      archivedAt: json['archived_at']?.toString(),
      slideCount: parsedSlideCount ?? parsedMedia.length,
      media: parsedMedia,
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

  String get fullImageUrl =>
      ApiConstants.getMediaUrl(image, mediaType: mediaType);
  int get effectiveSlideCount => media.isNotEmpty ? media.length : slideCount;
  bool get isVideoPost =>
      media.isNotEmpty ? media.first.isVideo : mediaType.toLowerCase() == 'video';

  PostModel copyWith({
    int? id,
    String? caption,
    String? image,
    String? mediaType,
    String? createDate,
    String? updatedDate,
    bool? isArchived,
    String? archivedAt,
    int? slideCount,
    List<PostMediaModel>? media,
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
      mediaType: mediaType ?? this.mediaType,
      createDate: createDate ?? this.createDate,
      updatedDate: updatedDate ?? this.updatedDate,
      isArchived: isArchived ?? this.isArchived,
      archivedAt: archivedAt ?? this.archivedAt,
      slideCount: slideCount ?? this.slideCount,
      media: media ?? this.media,
      author: author ?? this.author,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLiked: isLiked ?? this.isLiked,
      latestCommentText: latestCommentText ?? this.latestCommentText,
      latestCommentUser: latestCommentUser ?? this.latestCommentUser,
    );
  }
}
