import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/model/post_model.dart';

class DmMessageModel {
  final int id;
  final int conversationId;
  final int senderId;
  final String body;
  final String mediaUrl;
  final String mediaType;
  final bool isRead;
  final bool isDeleted;
  final String createdAt;

  DmMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    this.mediaUrl = '',
    this.mediaType = 'text',
    this.isRead = false,
    this.isDeleted = false,
    this.createdAt = '',
  });

  factory DmMessageModel.fromJson(Map<String, dynamic> json) {
    return DmMessageModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      conversationId:
          int.tryParse(json['conversation_id']?.toString() ?? '') ?? 0,
      senderId: int.tryParse(json['sender_id']?.toString() ?? '') ?? 0,
      body: json['body']?.toString() ?? '',
      mediaUrl: json['media_url']?.toString() ?? '',
      mediaType: json['media_type']?.toString() ?? 'text',
      isRead: json['is_read'] == true || json['is_read'] == 1,
      isDeleted: json['is_deleted'] == true || json['is_deleted'] == 1,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  bool get hasImage => !isDeleted && mediaUrl.isNotEmpty;
  String get fullMediaUrl => ApiConstants.getImageUrl(mediaUrl);

  DmMessageModel copyWith({
    String? body,
    String? mediaUrl,
    bool? isRead,
    bool? isDeleted,
  }) {
    return DmMessageModel(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      body: body ?? this.body,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType,
      isRead: isRead ?? this.isRead,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt,
    );
  }
}

class DmConversationModel {
  final int id;
  final String lastMessageAt;
  final int unreadCount;
  final DmMessageModel? lastMessage;
  final AuthorModel otherUser;

  DmConversationModel({
    required this.id,
    required this.lastMessageAt,
    this.unreadCount = 0,
    this.lastMessage,
    required this.otherUser,
  });

  factory DmConversationModel.fromJson(Map<String, dynamic> json) {
    return DmConversationModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      lastMessageAt: json['last_message_at']?.toString() ?? '',
      unreadCount: int.tryParse(json['unread_count']?.toString() ?? '') ?? 0,
      lastMessage: json['last_message'] is Map
          ? DmMessageModel.fromJson(
              Map<String, dynamic>.from(json['last_message']),
            )
          : null,
      otherUser: AuthorModel.fromJson(
        Map<String, dynamic>.from(json['other_user'] ?? {}),
      ),
    );
  }

  DmConversationModel copyWith({
    String? lastMessageAt,
    int? unreadCount,
    DmMessageModel? lastMessage,
  }) {
    return DmConversationModel(
      id: id,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessage: lastMessage ?? this.lastMessage,
      otherUser: otherUser,
    );
  }
}
