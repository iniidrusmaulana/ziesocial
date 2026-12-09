class ApiConstants {
  // Base server URL
  static String get serverBaseUrl => 'http://localhost/ziesocial';
  static String get baseUrl => '$serverBaseUrl/api';

  // Auth
  static String get login => '$baseUrl/auth/login.php';
  static String get register => '$baseUrl/auth/register.php';

  // Posts
  static String get createPost => '$baseUrl/posts/create.php';
  static String get readPosts => '$baseUrl/posts/read.php';
  static String get updatePost => '$baseUrl/posts/update.php';
  static String get deletePost => '$baseUrl/posts/delete.php';
  static String get archivePost => '$baseUrl/posts/archive.php';
  static String get restorePost => '$baseUrl/posts/restore.php';
  static String get archivedPosts => '$baseUrl/posts/archived.php';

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
}
