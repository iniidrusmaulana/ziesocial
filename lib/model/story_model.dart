import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/model/post_model.dart';

class StoryModel {
  final int id;
  final int userId;
  final String mediaUrl;
  final String caption;
  final String mediaType;
  final String createdAt;
  final String expiresAt;
  final int remainingSeconds;
  final int viewCount;
  final List<StoryViewerModel> recentViewers;
  final bool isViewed;
  final bool isArchived;
  final String? archivedAt;
  final String archiveSource;
  final bool allowReshare;
  final bool canReshare;
  final int? sourceStoryId;
  final AuthorModel? sourceUser;
  final List<AuthorModel> mentionedUsers;
  final String authorUsername;
  final String authorName;
  final String authorAvatar;

  StoryModel({
    required this.id,
    required this.userId,
    required this.mediaUrl,
    required this.caption,
    required this.mediaType,
    required this.createdAt,
    required this.expiresAt,
    required this.remainingSeconds,
    this.viewCount = 0,
    this.recentViewers = const [],
    this.isViewed = false,
    this.isArchived = false,
    this.archivedAt,
    this.archiveSource = 'manual',
    this.allowReshare = true,
    this.canReshare = false,
    this.sourceStoryId,
    this.sourceUser,
    this.mentionedUsers = const [],
    this.authorUsername = '',
    this.authorName = '',
    this.authorAvatar = '',
  });

  factory StoryModel.fromJson(Map<String, dynamic> json) {
    final parsedRemaining =
        int.tryParse(json['remaining_seconds']?.toString() ?? '');
    int remaining = parsedRemaining ?? 0;
    if (parsedRemaining == null && json['expires_at'] != null) {
      final exp = DateTime.tryParse(json['expires_at'].toString());
      if (exp != null) {
        final diff = exp.difference(DateTime.now()).inSeconds;
        remaining = diff > 0 ? diff : 0;
      }
    }

    final rawRecentViewers = json['recent_viewers'] as List? ?? const [];
    final rawMentioned = json['mentioned_users'] as List? ?? const [];

    return StoryModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      userId: int.tryParse(json['user_id']?.toString() ?? '') ?? 0,
      mediaUrl: json['media_url']?.toString() ?? '',
      caption: json['caption']?.toString() ?? '',
      mediaType: json['media_type']?.toString() ?? 'image',
      createdAt: json['created_at']?.toString() ?? '',
      expiresAt: json['expires_at']?.toString() ?? '',
      remainingSeconds: remaining < 0 ? 0 : remaining,
      viewCount: int.tryParse(json['view_count']?.toString() ?? '') ?? 0,
      recentViewers: rawRecentViewers
          .map(
            (v) => StoryViewerModel.fromJson(Map<String, dynamic>.from(v)),
          )
          .toList(),
      isViewed: json['is_viewed'] == true || json['is_viewed'] == 1,
      isArchived: json['is_archived'] == true || json['is_archived'] == 1,
      archivedAt: json['archived_at']?.toString(),
      archiveSource: json['archive_source']?.toString() ??
          (remaining <= 0 ? 'auto' : 'manual'),
      allowReshare: json['allow_reshare'] == null
          ? true
          : (json['allow_reshare'] == true || json['allow_reshare'] == 1),
      canReshare: json['can_reshare'] == true || json['can_reshare'] == 1,
      sourceStoryId: json['source_story_id'] != null
          ? int.tryParse(json['source_story_id'].toString())
          : null,
      sourceUser: json['source_user'] is Map
          ? AuthorModel.fromJson(Map<String, dynamic>.from(json['source_user']))
          : null,
      mentionedUsers: rawMentioned
          .map((m) => AuthorModel.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      authorUsername: json['author_username']?.toString() ?? '',
      authorName: json['author_name']?.toString() ?? '',
      authorAvatar: json['author_avatar']?.toString() ?? '',
    );
  }

  String get fullMediaUrl => ApiConstants.getImageUrl(mediaUrl);
  String get fullAuthorAvatarUrl => ApiConstants.getImageUrl(authorAvatar);
  bool get isVideo => mediaType.toLowerCase() == 'video';
  bool get isExpired => remainingSeconds <= 0;
  bool get isAutoArchived => archiveSource == 'auto';

  String get remainingTimeLabel {
    if (remainingSeconds <= 0) return 'Sudah lewat 24 jam';
    final hours = remainingSeconds ~/ 3600;
    final minutes = (remainingSeconds % 3600) ~/ 60;
    if (hours >= 1) {
      return 'Sisa $hours jam';
    }
    if (minutes >= 1) {
      return 'Sisa $minutes menit';
    }
    return 'Sisa < 1 menit';
  }

  StoryModel copyWith({
    int? id,
    int? userId,
    String? mediaUrl,
    String? caption,
    String? mediaType,
    String? createdAt,
    String? expiresAt,
    int? remainingSeconds,
    int? viewCount,
    List<StoryViewerModel>? recentViewers,
    bool? isViewed,
    bool? isArchived,
    String? archivedAt,
    String? archiveSource,
    bool? allowReshare,
    bool? canReshare,
    int? sourceStoryId,
    AuthorModel? sourceUser,
    List<AuthorModel>? mentionedUsers,
    String? authorUsername,
    String? authorName,
    String? authorAvatar,
  }) {
    return StoryModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      caption: caption ?? this.caption,
      mediaType: mediaType ?? this.mediaType,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      viewCount: viewCount ?? this.viewCount,
      recentViewers: recentViewers ?? this.recentViewers,
      isViewed: isViewed ?? this.isViewed,
      isArchived: isArchived ?? this.isArchived,
      archivedAt: archivedAt ?? this.archivedAt,
      archiveSource: archiveSource ?? this.archiveSource,
      allowReshare: allowReshare ?? this.allowReshare,
      canReshare: canReshare ?? this.canReshare,
      sourceStoryId: sourceStoryId ?? this.sourceStoryId,
      sourceUser: sourceUser ?? this.sourceUser,
      mentionedUsers: mentionedUsers ?? this.mentionedUsers,
      authorUsername: authorUsername ?? this.authorUsername,
      authorName: authorName ?? this.authorName,
      authorAvatar: authorAvatar ?? this.authorAvatar,
    );
  }
}

class StoryViewerModel {
  final int viewerId;
  final String username;
  final String name;
  final String avatar;
  final String viewedAt;

  StoryViewerModel({
    required this.viewerId,
    required this.username,
    required this.name,
    required this.avatar,
    required this.viewedAt,
  });

  factory StoryViewerModel.fromJson(Map<String, dynamic> json) {
    return StoryViewerModel(
      viewerId: int.tryParse(
            (json['viewer_id'] ?? json['id'])?.toString() ?? '',
          ) ??
          0,
      username: json['username']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      avatar: json['avatar']?.toString() ?? '',
      viewedAt: json['viewed_at']?.toString() ?? '',
    );
  }

  String get fullAvatarUrl => ApiConstants.getImageUrl(avatar);
}

class StoryGroupModel {
  final AuthorModel user;
  final List<StoryModel> stories;

  StoryGroupModel({
    required this.user,
    required this.stories,
  });

  bool get hasUnviewed => stories.any((s) => !s.isViewed);

  factory StoryGroupModel.fromJson(Map<String, dynamic> json) {
    final rawStories = json['stories'] as List? ?? [];
    final user = AuthorModel.fromJson(
      Map<String, dynamic>.from(json['user'] ?? {}),
    );
    return StoryGroupModel(
      user: user,
      stories: rawStories
          .map((item) => StoryModel.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  StoryGroupModel copyWith({
    AuthorModel? user,
    List<StoryModel>? stories,
  }) {
    return StoryGroupModel(
      user: user ?? this.user,
      stories: stories ?? this.stories,
    );
  }
}
