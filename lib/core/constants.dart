class ApiConstants {
  // Base server URL
  static String get serverBaseUrl => 'http://localhost/ziesocial';
  static String get baseUrl => '$serverBaseUrl/api';

  // Auth
  static String get login => '$baseUrl/auth/login.php';
  static String get register => '$baseUrl/auth/register.php';

  // Limits
  static const int maxPostSlides = 20;
  static const int maxPostImageBytes = 10 * 1024 * 1024;
  static const int maxPostVideoBytes = 100 * 1024 * 1024;
  static const int maxPostVideoSeconds = 60;

  // Posts
  static String get createPost => '$baseUrl/posts/create.php';
  static String get uploadPostSlide => '$baseUrl/posts/upload_slide.php';
  static String get readPosts => '$baseUrl/posts/read.php';
  static String get updatePost => '$baseUrl/posts/update.php';
  static String get deletePost => '$baseUrl/posts/delete.php';
  static String get archivePost => '$baseUrl/posts/archive.php';
  static String get restorePost => '$baseUrl/posts/restore.php';
  static String get archivedPosts => '$baseUrl/posts/archived.php';

  // Media streaming
  static String get mediaStream => '$baseUrl/media/stream.php';

  // Likes
  static String get toggleLike => '$baseUrl/likes/toggle.php';

  // Comments
  static String get readComments => '$baseUrl/comments/read.php';
  static String get readCommentReplies => '$baseUrl/comments/replies.php';
  static String get createComment => '$baseUrl/comments/create.php';
  static String get deleteComment => '$baseUrl/comments/delete.php';
  static String get toggleCommentLike => '$baseUrl/comments/like.php';

  // Follows
  static String get toggleFollow => '$baseUrl/follows/toggle.php';

  // Users & Profile
  static String get userProfile => '$baseUrl/users/profile.php';
  static String get updateProfile => '$baseUrl/users/update.php';
  static String get searchUsers => '$baseUrl/users/search.php';

  // Notifications
  static String get readNotifications => '$baseUrl/notifications/read.php';

  // Stories
  static String get createStory => '$baseUrl/stories/create.php';
  static String get readStories => '$baseUrl/stories/read.php';
  static String get viewStory => '$baseUrl/stories/view.php';
  static String get storyViewers => '$baseUrl/stories/viewers.php';
  static String get archiveStory => '$baseUrl/stories/archive.php';
  static String get archivedStories => '$baseUrl/stories/archived.php';
  static String get restoreStory => '$baseUrl/stories/restore.php';
  static String get deleteStory => '$baseUrl/stories/delete.php';
  static String get reshareStory => '$baseUrl/stories/reshare.php';
  static String get toggleStoryReshare => '$baseUrl/stories/toggle_reshare.php';

  // Mentions
  static String get mentionSuggest => '$baseUrl/mentions/suggest.php';

  // Highlights
  static String get highlightsCreate => '$baseUrl/highlights/create.php';
  static String get highlightsRead => '$baseUrl/highlights/read.php';
  static String get highlightsUpdate => '$baseUrl/highlights/update.php';
  static String get highlightsDelete => '$baseUrl/highlights/delete.php';
  static String get highlightsAddItem => '$baseUrl/highlights/add_item.php';
  static String get highlightsRemoveItem =>
      '$baseUrl/highlights/remove_item.php';
  static String get highlightsReorder => '$baseUrl/highlights/reorder.php';

  // Direct Messages
  static String get dmConversations => '$baseUrl/dm/conversations.php';
  static String get dmStart => '$baseUrl/dm/start.php';
  static String get dmMessages => '$baseUrl/dm/messages.php';
  static String get dmSend => '$baseUrl/dm/send.php';
  static String get dmMarkRead => '$baseUrl/dm/mark_read.php';
  static String get dmUnsend => '$baseUrl/dm/unsend.php';
  static String get dmUnreadCount => '$baseUrl/dm/unread_count.php';

  // Memories
  static String get todayMemories => '$baseUrl/memories/today.php';
  static String get shareMemory => '$baseUrl/memories/share.php';

  // Helper untuk mendapatkan full URL gambar (gambar post / avatar)
  static String getImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    return '$serverBaseUrl/$cleanPath';
  }

  static String getMediaUrl(String? path, {String? mediaType}) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('blob:')) {
      return path;
    }
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    if (mediaType != null &&
        mediaType.toLowerCase() == 'video' &&
        cleanPath.startsWith('uploads/')) {
      return '$mediaStream?file=${Uri.encodeQueryComponent(cleanPath)}';
    }
    return '$serverBaseUrl/$cleanPath';
  }
}
