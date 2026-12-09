import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/user_model.dart';

class ProfileModel {
  final UserModel user;
  final int followersCount;
  final int followingCount;
  final int postsCount;
  final bool isFollowing;
  final bool hasActiveStory;
  final bool hasUnseenStory;
  final List<PostModel> posts;

  ProfileModel({
    required this.user,
    required this.followersCount,
    required this.followingCount,
    required this.postsCount,
    required this.isFollowing,
    this.hasActiveStory = false,
    this.hasUnseenStory = false,
    required this.posts,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final rawPosts = json['posts'] as List? ?? [];
    return ProfileModel(
      user: UserModel.fromJson(Map<String, dynamic>.from(json['user'] ?? {})),
      followersCount:
          int.tryParse(json['followers_count']?.toString() ?? '') ?? 0,
      followingCount:
          int.tryParse(json['following_count']?.toString() ?? '') ?? 0,
      postsCount: int.tryParse(json['posts_count']?.toString() ?? '') ?? 0,
      isFollowing: json['is_following'] == true || json['is_following'] == 1,
      hasActiveStory:
          json['has_active_story'] == true || json['has_active_story'] == 1,
      hasUnseenStory:
          json['has_unseen_story'] == true || json['has_unseen_story'] == 1,
      posts: rawPosts
          .map((item) => PostModel.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  ProfileModel copyWith({
    UserModel? user,
    int? followersCount,
    int? followingCount,
    int? postsCount,
    bool? isFollowing,
    bool? hasActiveStory,
    bool? hasUnseenStory,
    List<PostModel>? posts,
  }) {
    return ProfileModel(
      user: user ?? this.user,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      postsCount: postsCount ?? this.postsCount,
      isFollowing: isFollowing ?? this.isFollowing,
      hasActiveStory: hasActiveStory ?? this.hasActiveStory,
      hasUnseenStory: hasUnseenStory ?? this.hasUnseenStory,
      posts: posts ?? this.posts,
    );
  }
}
