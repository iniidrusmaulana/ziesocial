import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/view/comments_modal.dart';
import 'package:ziesocial/view/edit_post_view.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/viewmodel/comment_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/profile_viewmodel.dart';
import 'package:ziesocial/widget/feed_video_player.dart';
import 'package:ziesocial/widget/mention_text.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class PostCard extends StatefulWidget {
  final PostModel post;
  final VoidCallback? onPostUpdated;
  final ValueChanged<int>? onPostArchived;

  const PostCard({
    super.key,
    required this.post,
    this.onPostUpdated,
    this.onPostArchived,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _showHeartPop = false;
  Timer? _heartTimer;
  final TextEditingController _quickCommentController = TextEditingController();
  final PageController _slidePageController = PageController();
  int _currentSlideIndex = 0;
  bool _isPostingComment = false;

  @override
  void dispose() {
    _heartTimer?.cancel();
    _quickCommentController.dispose();
    _slidePageController.dispose();
    super.dispose();
  }

  void _preloadAdjacentSlides(List<PostMediaModel> slides, int index) {
    if (!mounted) return;
    for (final adj in [index - 1, index + 1]) {
      if (adj >= 0 && adj < slides.length && !slides[adj].isVideo) {
        final url = slides[adj].fullUrl;
        if (url.isNotEmpty) {
          precacheImage(NetworkImage(url), context).catchError((_) {});
        }
      }
    }
  }

  void _requireLoginPrompt(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: StitchColors.surfaceContainerHigh,
        content: Text(
          message,
          style: const TextStyle(color: StitchColors.onSurface),
        ),
      ),
    );
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.login),
        builder: (_) => const LoginView(),
      ),
    );
  }

  Future<void> _handleToggleLike({bool onlyLike = false}) async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      _requireLoginPrompt('Silakan login untuk menyukai postingan.');
      return;
    }

    if (onlyLike && widget.post.isLiked) {
      return;
    }

    final userId = int.tryParse(currentUser.id) ?? 0;
    await context.read<PostViewModel>().toggleLike(
          userId: userId,
          postId: widget.post.id,
        );
  }

  void _handleDoubleTapLike() {
    setState(() {
      _showHeartPop = true;
    });
    _heartTimer?.cancel();
    _heartTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _showHeartPop = false;
        });
      }
    });
    _handleToggleLike(onlyLike: true);
  }

  Future<void> _handleFollowToggle() async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      _requireLoginPrompt('Silakan login untuk mengikuti pengguna.');
      return;
    }

    final authorId = widget.post.author?.id ?? 0;
    final followerId = int.tryParse(currentUser.id) ?? 0;
    if (authorId <= 0 || followerId <= 0 || authorId == followerId) return;

    final isNowFollowing =
        await context.read<PostViewModel>().toggleFollowAuthor(
              followerId: followerId,
              followingId: authorId,
            );

    if (!mounted || isNowFollowing == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: StitchColors.surfaceContainerHigh,
        duration: const Duration(seconds: 1),
        content: Text(
          isNowFollowing
              ? 'Mengikuti @${widget.post.author?.username ?? ''}'
              : 'Berhenti mengikuti @${widget.post.author?.username ?? ''}',
          style: const TextStyle(color: StitchColors.onSurface),
        ),
      ),
    );
  }

  Future<void> _submitQuickComment() async {
    final text = _quickCommentController.text.trim();
    if (text.isEmpty || _isPostingComment) return;

    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      _requireLoginPrompt('Silakan login untuk menambahkan komentar.');
      return;
    }

    setState(() => _isPostingComment = true);
    final userId = int.tryParse(currentUser.id) ?? 0;
    final newCount = await context.read<CommentViewModel>().addComment(
          userId: userId,
          postId: widget.post.id,
          text: text,
        );

    if (!mounted) return;
    setState(() => _isPostingComment = false);

    if (newCount != null) {
      _quickCommentController.clear();
      FocusScope.of(context).unfocus();
      context.read<PostViewModel>().updateCommentCount(
            widget.post.id,
            newCount,
            latestCommentText: text,
            latestCommentUser: currentUser.username,
          );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          duration: Duration(seconds: 1),
          content: Text(
            'Komentar terkirim.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
    }
  }

  void _openAuthorProfile() {
    final authorId = widget.post.author?.id ?? 0;
    if (authorId <= 0) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileView(userId: authorId),
      ),
    ).then((_) {
      widget.onPostUpdated?.call();
    });
  }

  Future<void> _confirmDeletePost(int currentUserId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: const Text(
          'Hapus Postingan',
          style: TextStyle(color: StitchColors.onSurface),
        ),
        content: const Text(
          'Apakah Anda yakin ingin menghapus postingan ini secara permanen?',
          style: TextStyle(color: StitchColors.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: StitchColors.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: StitchColors.errorContainer,
              foregroundColor: StitchColors.error,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final success = await context.read<PostViewModel>().deletePost(
            userId: currentUserId,
            postId: widget.post.id,
          );

      if (!mounted) return;
      if (success) {
        final profileVM = context.read<ProfileViewModel>();
        if (profileVM.profile != null &&
            int.tryParse(profileVM.profile!.user.id) == currentUserId) {
          profileVM.fetchProfile(
            userId: currentUserId,
            currentUserId: currentUserId,
          );
        }
        widget.onPostUpdated?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: StitchColors.surfaceContainerHigh,
            content: Text(
              'Postingan berhasil dihapus.',
              style: TextStyle(color: StitchColors.onSurface),
            ),
          ),
        );
      } else {
        final err = context.read<PostViewModel>().errorMessage ??
            'Gagal menghapus postingan.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    }
  }

  Future<void> _archivePost(int currentUserId) async {
    final postVM = context.read<PostViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final postId = widget.post.id;
    final onArchived = widget.onPostArchived;
    final onUpdated = widget.onPostUpdated;

    final success = await postVM.archivePost(
      userId: currentUserId,
      postId: postId,
    );

    if (success) {
      onArchived?.call(postId);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: const Text(
            'Postingan diarsipkan.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
          action: SnackBarAction(
            label: 'Urungkan',
            textColor: StitchColors.secondaryContainer,
            onPressed: () async {
              final restored = await postVM.restorePost(
                userId: currentUserId,
                postId: postId,
              );
              if (restored) {
                onUpdated?.call();
                messenger.showSnackBar(
                  const SnackBar(
                    backgroundColor: StitchColors.surfaceContainerHigh,
                    content: Text(
                      'Pengarsipan dibatalkan.',
                      style: TextStyle(color: StitchColors.onSurface),
                    ),
                  ),
                );
              }
            },
          ),
        ),
      );
    } else {
      final err = postVM.errorMessage ?? 'Gagal mengarsipkan postingan.';
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            err,
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
    }
  }

  void _showPostOptions(bool isOwner, int currentUserId, String username) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: false,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              8,
              12,
              8,
              ShellLayoutMetrics.modalBottomPadding(ctx),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: StitchColors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.person_outline,
                    color: StitchColors.secondaryContainer,
                  ),
                  title: Text(
                    'Lihat Profil @$username',
                    style: const TextStyle(color: StitchColors.onSurface),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAuthorProfile();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.mode_comment_outlined,
                    color: StitchColors.primary,
                  ),
                  title: const Text(
                    'Lihat & Tambah Komentar',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    CommentsModal.show(context, widget.post);
                  },
                ),
                if (isOwner) ...[
                  const Divider(color: StitchColors.outlineVariant, height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.edit_outlined,
                      color: StitchColors.secondary,
                    ),
                    title: const Text(
                      'Edit Postingan',
                      style: TextStyle(color: StitchColors.onSurface),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final updated = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => EditPostView(post: widget.post),
                        ),
                      );
                      if (updated == true && mounted) {
                        context
                            .read<PostViewModel>()
                            .fetchPosts(currentUserId: currentUserId);
                        widget.onPostUpdated?.call();
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.archive_outlined,
                      color: StitchColors.secondaryContainer,
                    ),
                    title: const Text(
                      'Arsipkan',
                      style: TextStyle(color: StitchColors.onSurface),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _archivePost(currentUserId);
                    },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: StitchColors.error,
                    ),
                    title: const Text(
                      'Hapus Postingan',
                      style: TextStyle(
                        color: StitchColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _confirmDeletePost(currentUserId);
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final currentUser = context.watch<LoginViewModel>().user;
    final postVM = context.watch<PostViewModel>();
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) ?? 0 : 0;
    final isCurrentUserPost =
        currentUserId > 0 && post.author?.id == currentUserId;

    final username = isCurrentUserPost && currentUser!.username.isNotEmpty
        ? currentUser.username
        : (post.author?.username.isNotEmpty == true
            ? post.author!.username
            : (post.author?.name ?? 'anonim'));
    final authorName = isCurrentUserPost && currentUser!.name.isNotEmpty
        ? currentUser.name
        : (post.author?.name.isNotEmpty == true
            ? post.author!.name
            : username);
    final avatarUrl = isCurrentUserPost
        ? currentUser!.fullAvatarUrl
        : (post.author?.fullAvatarUrl ?? '');
    final isBookmarked = postVM.isBookmarked(post.id);
    final isFollowed = post.author?.isFollowed ?? false;

    final tags = _extractHashtags(post.caption);
    final cleanCaption = _stripTrailingHashtags(post.caption);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: StitchColors.surfaceContainer.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: StitchColors.outlineVariant.withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Card Header (Avatar Ring, Name + Verified + Follow Badge, Options)
          Row(
            children: [
              GestureDetector(
                onTap: _openAuthorProfile,
                child: Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: StitchColors.storyRingGradient,
                    boxShadow: [
                      BoxShadow(
                        color: StitchColors.secondaryContainer
                            .withValues(alpha: 0.35),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(1.5),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: StitchColors.surface,
                    ),
                    child: UserAvatar(
                      radius: 18,
                      imageUrl: avatarUrl,
                      displayName: authorName,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const Gap(10),
              Expanded(
                child: GestureDetector(
                  onTap: _openAuthorProfile,
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              authorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                                color: StitchColors.onSurface,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const Gap(5),
                          const Icon(
                            Icons.verified,
                            size: 15,
                            color: StitchColors.secondaryContainer,
                          ),
                          if (!isCurrentUserPost &&
                              (post.author?.id ?? 0) > 0) ...[
                            const Gap(8),
                            GestureDetector(
                              onTap: _handleFollowToggle,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isFollowed
                                      ? StitchColors.secondaryContainer
                                          .withValues(alpha: 0.15)
                                      : StitchColors.primaryContainer
                                          .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isFollowed ? 'Followed' : 'Follow',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: isFollowed
                                        ? StitchColors.secondaryContainer
                                        : StitchColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const Gap(2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: StitchColors.secondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (post.createDate.isNotEmpty) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 5),
                              child: Text(
                                '•',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: StitchColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Text(
                              _formatDate(post.createDate),
                              style: const TextStyle(
                                fontSize: 12,
                                color: StitchColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Material(
                color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.55),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () =>
                      _showPostOptions(isCurrentUserPost, currentUserId, username),
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.more_horiz,
                      color: StitchColors.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const Gap(14),

          // 2. Post Media (Multi-Slide Carousel + Feed Video + Double-Tap Heart)
          if (post.media.isNotEmpty)
            _buildMediaCarousel(context, post),

          const Gap(14),

          // 3. Action Buttons Row (Like Pill, Comment Pill, Share, Bookmark)
          Row(
            children: [
              // Like Pill Button
              Material(
                color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _handleToggleLike(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: post.isLiked
                          ? [
                              BoxShadow(
                                color: StitchColors.pinkGlow
                                    .withValues(alpha: 0.18),
                                blurRadius: 12,
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          post.isLiked
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 20,
                          color: post.isLiked
                              ? StitchColors.pinkAccent
                              : StitchColors.onSurfaceVariant,
                        ),
                        const Gap(6),
                        Text(
                          '${post.likeCount}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: StitchColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Gap(8),

              // Comment Pill Button
              Material(
                color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => CommentsModal.show(context, post),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.mode_comment_outlined,
                          size: 19,
                          color: StitchColors.onSurfaceVariant,
                        ),
                        const Gap(6),
                        Text(
                          '${post.commentCount}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: StitchColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Gap(8),

              // Share / Send Button
              Material(
                color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    final shareText =
                        'Postingan @$username di ZieSocial: "${post.caption}" (${post.fullImageUrl})';
                    Clipboard.setData(ClipboardData(text: shareText));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: StitchColors.surfaceContainerHigh,
                        duration: Duration(seconds: 2),
                        content: Text(
                          'Tautan & caption postingan disalin ke clipboard!',
                          style: TextStyle(color: StitchColors.onSurface),
                        ),
                      ),
                    );
                  },
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.send_rounded,
                      size: 18,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),

              const Spacer(),

              // Bookmark Button
              Material(
                color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.45),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    final added =
                        context.read<PostViewModel>().toggleBookmark(post.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: StitchColors.surfaceContainerHigh,
                        duration: const Duration(seconds: 1),
                        content: Text(
                          added
                              ? 'Disimpan ke koleksi Bookmark.'
                              : 'Dihapus dari Bookmark.',
                          style: const TextStyle(color: StitchColors.onSurface),
                        ),
                      ),
                    );
                  },
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      size: 20,
                      color: isBookmarked
                          ? StitchColors.secondaryContainer
                          : StitchColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // 4. Caption & Hashtags
          if (post.caption.isNotEmpty) ...[
            const Gap(12),
            MentionText(
              prefixText: '@$username  ',
              prefixStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                color: StitchColors.primary,
                fontSize: 14,
              ),
              text: cleanCaption.isNotEmpty ? cleanCaption : post.caption,
              style: const TextStyle(
                fontSize: 14,
                color: StitchColors.onSurface,
                height: 1.4,
              ),
            ),
            if (tags.isNotEmpty) ...[
              const Gap(4),
              Text(
                tags.join(' '),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: StitchColors.secondaryContainer,
                ),
              ),
            ],
          ],

          // 5. Comments Preview Glass Pod
          if (post.commentCount > 0) ...[
            const Gap(12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => CommentsModal.show(context, post),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      StitchColors.surfaceContainerLow.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lihat semua ${post.commentCount} komentar',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: StitchColors.onSurfaceVariant
                            .withValues(alpha: 0.85),
                      ),
                    ),
                    if (post.latestCommentText != null &&
                        post.latestCommentText!.isNotEmpty) ...[
                      const Gap(6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${post.latestCommentUser ?? 'user'} ',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.primary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              post.latestCommentText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: StitchColors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],

          // 6. Interactive Quick Comment Input Field
          const Gap(12),
          Row(
            children: [
              UserAvatar(
                radius: 14,
                imageUrl: currentUser?.fullAvatarUrl,
                displayName: currentUser?.name,
                fontSize: 11,
              ),
              const Gap(10),
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.only(left: 14, right: 6),
                  decoration: BoxDecoration(
                    color: StitchColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color:
                          StitchColors.outlineVariant.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _quickCommentController,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: StitchColors.onSurface,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tambahkan komentar untuk @$username...',
                            hintStyle: TextStyle(
                              fontSize: 12,
                              color: StitchColors.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onSubmitted: (_) => _submitQuickComment(),
                        ),
                      ),
                      TextButton(
                        onPressed:
                            _isPostingComment ? null : _submitQuickComment,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: _isPostingComment
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: StitchColors.secondaryContainer,
                                ),
                              )
                            : const Text(
                                'Post',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: StitchColors.secondaryContainer,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMediaCarousel(BuildContext context, PostModel post) {
    final slides = post.media;
    final hasMultiple = slides.length > 1;
    final safeIndex = _currentSlideIndex.clamp(0, slides.length - 1);
    final isWideScreen = MediaQuery.sizeOf(context).width >= 600;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            width: double.infinity,
            height: 360,
            color: StitchColors.surfaceContainerLowest,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PageView.builder(
                  controller: _slidePageController,
                  itemCount: slides.length,
                  onPageChanged: (idx) {
                    setState(() => _currentSlideIndex = idx);
                    _preloadAdjacentSlides(slides, idx);
                  },
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    if (slide.isVideo) {
                      return FeedVideoPlayer(
                        key: ValueKey<String>(
                          'post_${post.id}_s_${slide.id}_$index',
                        ),
                        playerId: 'post_${post.id}_slide_${slide.id}_$index',
                        videoUrl: slide.fullUrl,
                        isActiveSlide: index == safeIndex,
                        onDoubleTap: _handleDoubleTapLike,
                      );
                    }
                    return GestureDetector(
                      onDoubleTap: _handleDoubleTapLike,
                      child: Image.network(
                        slide.fullUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            alignment: Alignment.center,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: StitchColors.secondaryContainer,
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: StitchColors.surfaceContainerLowest,
                            alignment: Alignment.center,
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  size: 48,
                                  color: StitchColors.outline,
                                ),
                                Gap(8),
                                Text(
                                  'Gagal memuat gambar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: StitchColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),

                // Top-Right Badge (Slide Counter or Brand)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: StitchColors.surfaceContainerLowest
                          .withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12),
                      ),
                    ),
                    child: hasMultiple
                        ? Text(
                            '${safeIndex + 1}/${slides.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.onSurface,
                            ),
                          )
                        : const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                size: 13,
                                color: StitchColors.secondaryContainer,
                              ),
                              Gap(4),
                              Text(
                                'ZIESOCIAL',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: StitchColors.onSurface,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                // Wide-Screen Prev / Next Arrow Buttons
                if (hasMultiple && isWideScreen && safeIndex > 0)
                  Positioned(
                    left: 10,
                    child: _buildCarouselArrow(
                      icon: Icons.chevron_left_rounded,
                      onTap: () => _slidePageController.previousPage(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                  ),
                if (hasMultiple &&
                    isWideScreen &&
                    safeIndex < slides.length - 1)
                  Positioned(
                    right: 10,
                    child: _buildCarouselArrow(
                      icon: Icons.chevron_right_rounded,
                      onTap: () => _slidePageController.nextPage(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                  ),

                // Heart Splash Animation on Double Tap
                IgnorePointer(
                  child: AnimatedScale(
                    scale: _showHeartPop ? 1.0 : 0.4,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.elasticOut,
                    child: AnimatedOpacity(
                      opacity: _showHeartPop ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  StitchColors.pinkGlow.withValues(alpha: 0.6),
                              blurRadius: 32,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.favorite,
                          size: 88,
                          color: StitchColors.pinkGlow,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (hasMultiple) ...[
          const Gap(10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              slides.length > 8 ? 8 : slides.length,
              (dotIdx) {
                final int mappedIdx;
                if (slides.length <= 8) {
                  mappedIdx = dotIdx;
                } else {
                  final start = (safeIndex - 3).clamp(0, slides.length - 8);
                  mappedIdx = start + dotIdx;
                }
                final isActive = mappedIdx == safeIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  width: isActive ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: isActive
                        ? StitchColors.secondaryContainer
                        : StitchColors.outlineVariant.withValues(alpha: 0.5),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCarouselArrow({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  List<String> _extractHashtags(String text) {
    final regex = RegExp(r'#[a-zA-Z0-9_]+');
    return regex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  String _stripTrailingHashtags(String text) {
    return text.replaceAll(RegExp(r'(\s*#[a-zA-Z0-9_]+)+\s*$'), '').trim();
  }

  String _formatDate(String dateStr) {
    try {
      final parsed = DateTime.tryParse(dateStr);
      if (parsed != null) {
        final diff = DateTime.now().difference(parsed);
        if (diff.inMinutes < 1) return 'Baru saja';
        if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
        if (diff.inHours < 24) return '${diff.inHours}h ago';
        if (diff.inDays < 7) return '${diff.inDays}d ago';
      }
      final parts = dateStr.split(' ');
      if (parts.isNotEmpty) {
        return parts[0];
      }
    } catch (_) {}
    return dateStr;
  }
}
