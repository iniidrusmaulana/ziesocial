import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/model/post_model.dart';

class HighlightItemModel {
  final int id;
  final int highlightId;
  final int? storyId;
  final String mediaUrl;
  final String mediaType;
  final String caption;
  final int position;
  final String storyCreatedAt;

  HighlightItemModel({
    required this.id,
    required this.highlightId,
    this.storyId,
    required this.mediaUrl,
    this.mediaType = 'image',
    this.caption = '',
    this.position = 0,
    this.storyCreatedAt = '',
  });

  factory HighlightItemModel.fromJson(Map<String, dynamic> json) {
    return HighlightItemModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      highlightId: int.tryParse(json['highlight_id']?.toString() ?? '') ?? 0,
      storyId: json['story_id'] != null
          ? int.tryParse(json['story_id'].toString())
          : null,
      mediaUrl: json['media_url']?.toString() ?? '',
      mediaType: json['media_type']?.toString() ?? 'image',
      caption: json['caption']?.toString() ?? '',
      position: int.tryParse(json['position']?.toString() ?? '') ?? 0,
      storyCreatedAt: json['story_created_at']?.toString() ?? '',
    );
  }

  bool get isVideo => mediaType.toLowerCase() == 'video';
  String get fullMediaUrl =>
      ApiConstants.getMediaUrl(mediaUrl, mediaType: mediaType);
}

class HighlightModel {
  final int id;
  final int userId;
  final String title;
  final String coverUrl;
  final int position;
  final int itemCount;
  final AuthorModel? author;
  final List<HighlightItemModel> items;

  HighlightModel({
    required this.id,
    required this.userId,
    required this.title,
    this.coverUrl = '',
    this.position = 0,
    this.itemCount = 0,
    this.author,
    this.items = const [],
  });

  factory HighlightModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    return HighlightModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      userId: int.tryParse(json['user_id']?.toString() ?? '') ?? 0,
      title: json['title']?.toString() ?? '',
      coverUrl: json['cover_url']?.toString() ?? '',
      position: int.tryParse(json['position']?.toString() ?? '') ?? 0,
      itemCount: int.tryParse(json['item_count']?.toString() ?? '') ??
          rawItems.length,
      author: json['author'] is Map
          ? AuthorModel.fromJson(Map<String, dynamic>.from(json['author']))
          : null,
      items: rawItems
          .map(
            (i) => HighlightItemModel.fromJson(Map<String, dynamic>.from(i)),
          )
          .toList(),
    );
  }

  String get fullCoverUrl => ApiConstants.getImageUrl(coverUrl);

  HighlightModel copyWith({
    String? title,
    String? coverUrl,
    int? position,
    int? itemCount,
    AuthorModel? author,
    List<HighlightItemModel>? items,
  }) {
    return HighlightModel(
      id: id,
      userId: userId,
      title: title ?? this.title,
      coverUrl: coverUrl ?? this.coverUrl,
      position: position ?? this.position,
      itemCount: itemCount ?? this.itemCount,
      author: author ?? this.author,
      items: items ?? this.items,
    );
  }
}
