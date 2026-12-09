import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/comment_model.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/viewmodel/comment_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class CommentsModal extends StatefulWidget {
  final PostModel post;

  const CommentsModal({super.key, required this.post});

  static void show(BuildContext context, PostModel post) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CommentsModal(post: post),
    );
  }

  @override
  State<CommentsModal> createState() => _CommentsModalState();
}

class _CommentsModalState extends State<CommentsModal> {
  final TextEditingController _commentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CommentViewModel>().fetchComments(widget.post.id);
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      final navigator = Navigator.of(context);
      final rootNavigator = Navigator.of(context, rootNavigator: true);
      final messenger = ScaffoldMessenger.of(context);
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Silakan login untuk menambahkan komentar.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      rootNavigator.push(
        MaterialPageRoute(
          settings: const RouteSettings(name: ShellRouteNames.login),
          builder: (_) => const LoginView(),
        ),
      );
      return;
    }

    final userId = int.tryParse(currentUser.id) ?? 0;
    final newCount = await context.read<CommentViewModel>().addComment(
          userId: userId,
          postId: widget.post.id,
          text: text,
        );

    if (newCount != null) {
      _commentController.clear();
      if (mounted) {
        context.read<PostViewModel>().updateCommentCount(
              widget.post.id,
              newCount,
              latestCommentText: text,
              latestCommentUser: currentUser.username,
            );
      }
    }
  }

  Future<void> _deleteComment(CommentModel comment) async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: const Text(
          'Hapus Komentar',
          style: TextStyle(color: StitchColors.onSurface),
        ),
        content: const Text(
          'Apakah Anda yakin ingin menghapus komentar ini?',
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: StitchColors.error),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final userId = int.tryParse(currentUser.id) ?? 0;
      final newCount = await context.read<CommentViewModel>().deleteComment(
            userId: userId,
            commentId: comment.id,
            postId: widget.post.id,
          );

      if (newCount != null && mounted) {
        final remaining = context.read<CommentViewModel>().comments;
        final lastComment = remaining.isNotEmpty ? remaining.last : null;
        context.read<PostViewModel>().updateCommentCount(
              widget.post.id,
              newCount,
              latestCommentText: lastComment?.text ?? '',
              latestCommentUser: lastComment?.author?.username ?? '',
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final commentVM = context.watch<CommentViewModel>();
    final currentUser = context.watch<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) ?? 0 : 0;
    final postAuthorId = widget.post.author?.id ?? 0;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: StitchColors.surfaceContainer,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: StitchColors.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Komentar',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: StitchColors.onSurface,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: StitchColors.onSurfaceVariant,
                  ),
                  onPressed: () => Navigator.pop(context),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: StitchColors.outlineVariant),

          // List Komentar
          Expanded(
            child: _buildCommentList(commentVM, currentUserId, postAuthorId),
          ),

          const Divider(height: 1, color: StitchColors.outlineVariant),

          // Input Bar Komentar
          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: 14,
                right: 14,
                top: 10,
                bottom: ShellLayoutMetrics.modalBottomPadding(context),
              ),
              child: Row(
                children: [
                  UserAvatar(
                    radius: 17,
                    imageUrl: currentUser?.fullAvatarUrl,
                    displayName: currentUser?.name,
                    fontSize: 12,
                  ),
                  const Gap(10),
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(
                        color: StitchColors.onSurface,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        hintText: currentUser != null
                            ? 'Tambahkan komentar sebagai @${currentUser.username}...'
                            : 'Login untuk menulis komentar...',
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          color: StitchColors.onSurfaceVariant,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        filled: true,
                        fillColor: StitchColors.surfaceContainerLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      enabled: !commentVM.isSubmitting,
                      onSubmitted: (_) => _submitComment(),
                    ),
                  ),
                  const Gap(6),
                  if (commentVM.isSubmitting)
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: StitchColors.secondaryContainer,
                        ),
                      ),
                    )
                  else
                    IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: StitchColors.secondaryContainer,
                      ),
                      onPressed: _submitComment,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentList(
    CommentViewModel vm,
    int currentUserId,
    int postAuthorId,
  ) {
    if (vm.isLoading && vm.comments.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    if (vm.errorMessage != null && vm.comments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                vm.errorMessage!,
                style: const TextStyle(color: StitchColors.error),
              ),
              const Gap(8),
              ElevatedButton(
                onPressed: () => vm.fetchComments(widget.post.id),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (vm.comments.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada komentar.\nJadilah yang pertama berkomentar!',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: StitchColors.onSurfaceVariant,
            fontSize: 13.5,
          ),
        ),
      );
    }

    final currentUser = context.watch<LoginViewModel>().user;

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: vm.comments.length,
      itemBuilder: (context, index) {
        final comment = vm.comments[index];
        final isMyComment = currentUserId > 0 && comment.userId == currentUserId;
        final authorName = isMyComment && currentUser != null
            ? currentUser.name
            : (comment.author?.name ?? 'Anonim');
        final username = isMyComment && currentUser != null
            ? currentUser.username
            : (comment.author?.username ?? '');
        final avatarUrl = isMyComment && currentUser != null
            ? currentUser.fullAvatarUrl
            : (comment.author?.fullAvatarUrl ?? '');
        final isOwner = currentUserId > 0 &&
            (currentUserId == comment.userId || currentUserId == postAuthorId);

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () {
                  if (comment.author != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ProfileView(userId: comment.author!.id),
                      ),
                    );
                  }
                },
                child: UserAvatar(
                  radius: 17,
                  imageUrl: avatarUrl,
                  displayName: authorName,
                  fontSize: 12,
                ),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: StitchColors.onSurface,
                          height: 1.35,
                        ),
                        children: [
                          TextSpan(
                            text: '@$username  ',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: StitchColors.primary,
                            ),
                          ),
                          TextSpan(text: comment.text),
                        ],
                      ),
                    ),
                    const Gap(4),
                    Text(
                      comment.createDate,
                      style: const TextStyle(
                        fontSize: 11,
                        color: StitchColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (isOwner)
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: StitchColors.error,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  splashRadius: 16,
                  onPressed: () => _deleteComment(comment),
                ),
            ],
          ),
        );
      },
    );
  }
}
