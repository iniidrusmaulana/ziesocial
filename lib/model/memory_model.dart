import 'package:ziesocial/core/constants.dart';

class MemoryItemModel {
  final String itemType; // 'story' or 'post'
  final int id;
  final String mediaUrl;
  final String mediaType;
  final String caption;
  final String originalDate;
  final int yearsAgo;
  final int year;

  MemoryItemModel({
    required this.itemType,
    required this.id,
    required this.mediaUrl,
    required this.mediaType,
    required this.caption,
    required this.originalDate,
    required this.yearsAgo,
    required this.year,
  });

  factory MemoryItemModel.fromJson(Map<String, dynamic> json) {
    return MemoryItemModel(
      itemType: json['item_type']?.toString() ?? 'post',
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      mediaUrl: json['media_url']?.toString() ?? '',
      mediaType: json['media_type']?.toString() ?? 'image',
      caption: json['caption']?.toString() ?? '',
      originalDate: json['original_date']?.toString() ?? '',
      yearsAgo: int.tryParse(json['years_ago']?.toString() ?? '') ?? 1,
      year: int.tryParse(json['year']?.toString() ?? '') ?? DateTime.now().year - 1,
    );
  }

  String get fullMediaUrl => ApiConstants.getImageUrl(mediaUrl);
  bool get isVideo => mediaType.toLowerCase() == 'video';
  bool get isStory => itemType == 'story';
}

class MemoryYearGroupModel {
  final int yearsAgo;
  final int year;
  final List<MemoryItemModel> items;

  MemoryYearGroupModel({
    required this.yearsAgo,
    required this.year,
    required this.items,
  });

  factory MemoryYearGroupModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    return MemoryYearGroupModel(
      yearsAgo: int.tryParse(json['years_ago']?.toString() ?? '') ?? 1,
      year: int.tryParse(json['year']?.toString() ?? '') ?? DateTime.now().year - 1,
      items: rawItems
          .map(
            (e) => MemoryItemModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
    );
  }
}
