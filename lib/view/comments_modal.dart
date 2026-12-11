import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/comment_model.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/user_model.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/viewmodel/comment_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/widget/mention_suggestion_box.dart';
import 'package:ziesocial/widget/mention_text.dart';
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
  final FocusNode _inputFocusNode = FocusNode();

  int? _replyParentId;
  int? _replyToUserId;
  String? _replyToUsername;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<LoginViewModel>().user;
      final uid = user != null ? int.tryParse(user.id) : null;
      context.read<CommentViewModel>().fetchComments(
            widget.post.id,
            currentUserId: uid,
          );
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _redirectToLogin(String message) {
    final tabNavigator = Navigator.of(context);
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    tabNavigator.pop();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: StitchColors.surfaceContainerHigh,
        content: Text(
          message,
          style: const TextStyle(color: StitchColors.onSurface),
        ),
      ),
    );
    rootNavigator.push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.login),
        builder: (_) => const LoginView(),
      ),
    );
  }

  void _startReply(CommentModel target, String targetUsername) {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      _redirectToLogin('Silakan login untuk membalas komentar.');
      return;
    }

    final effectiveParentId =
        target.isReply ? target.parentId! : target.id;
    setState(() {
      _replyParentId = effectiveParentId;
      _replyToUserId = target.userId;
      _replyToUsername = targetUsername;
    });
    _inputFocusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyParentId = null;
      _replyToUserId = null;
      _replyToUsername = null;
    });
  }

  void _showErrorSnackBar(String? message) {
    if (!mounted || message == null || message.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: StitchColors.error,
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _handleToggleLike(CommentModel comment) async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      _redirectToLogin('Silakan login untuk menyukai komentar.');
      return;
    }

    final userId = int.tryParse(currentUser.id) ?? 0;
    if (userId <= 0) return;

    final commentVM = context.read<CommentViewModel>();
    final ok = await commentVM.toggleLike(
      userId: userId,
      commentId: comment.id,
    );
    if (!ok && mounted) {
      _showErrorSnackBar(commentVM.errorMessage);
    }
  }

  Future<void> _submitComment() async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      _redirectToLogin('Silakan login untuk menambahkan komentar.');
      return;
    }

    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final userId = int.tryParse(currentUser.id) ?? 0;
    final parentId = _replyParentId;
    final replyToUserId = _replyToUserId;

    final commentVM = context.read<CommentViewModel>();
    final newCount = await commentVM.addComment(
      userId: userId,
      postId: widget.post.id,
      text: text,
      parentId: parentId,
      replyToUserId: replyToUserId,
    );

    if (newCount != null && mounted) {
      _commentController.clear();
      _cancelReply();
      context.read<PostViewModel>().updateCommentCount(
            widget.post.id,
            newCount,
            latestCommentText: text,
            latestCommentUser: currentUser.username,
          );
    } else if (mounted) {
      _showErrorSnackBar(commentVM.errorMessage);
    }
  }

  Future<void> _deleteComment(CommentModel comment) async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: Text(
          comment.isReply ? 'Hapus Balasan' : 'Hapus Komentar',
          style: const TextStyle(color: StitchColors.onSurface),
        ),
        content: Text(
          comment.isReply
              ? 'Apakah Anda yakin ingin menghapus balasan ini?'
              : 'Menghapus komentar utama juga akan menghapus semua balasannya. Lanjutkan?',
          style: const TextStyle(color: StitchColors.onSurfaceVariant),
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
      final commentVM = context.read<CommentViewModel>();
      final newCount = await commentVM.deleteComment(
        userId: userId,
        commentId: comment.id,
        postId: widget.post.id,
        parentId: comment.parentId,
      );

      if (newCount != null && mounted) {
        final remaining = commentVM.comments;
        final latest = remaining.isNotEmpty ? remaining.first : null;
        context.read<PostViewModel>().updateCommentCount(
              widget.post.id,
              newCount,
              latestCommentText: latest?.text ?? '',
              latestCommentUser: latest?.author?.username ?? '',
            );
      } else if (mounted) {
        _showErrorSnackBar(commentVM.errorMessage);
      }
    }
  }

  String _formatCompactTime(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    final diff = DateTime.now().difference(parsed);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}j';
    if (diff.inDays < 7) return '${diff.inDays}h';
    final parts = dateStr.split(' ');
    return parts.isNotEmpty ? parts[0] : dateStr;
  }

  @override
  Widget build(BuildContext context) {
    final commentVM = context.watch<CommentViewModel>();
    final currentUser = context.watch<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) ?? 0 : 0;
    final postAuthorId = widget.post.author?.id ?? 0;

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
      decoration: const BoxDecoration(
        color: StitchColors.surfaceContainer,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: StitchColors.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Komentar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.onSurface,
                    ),
                  ),
                ),
                _buildSortChip(
                  label: 'Terbaru',
                  selected: commentVM.sortBy == 'newest',
                  onTap: () => commentVM.fetchComments(
                    widget.post.id,
                    currentUserId: currentUserId > 0 ? currentUserId : null,
                    sort: 'newest',
                  ),
                ),
                const Gap(6),
                _buildSortChip(
                  label: 'Populer',
                  selected: commentVM.sortBy == 'popular',
                  onTap: () => commentVM.fetchComments(
                    widget.post.id,
                    currentUserId: currentUserId > 0 ? currentUserId : null,
                    sort: 'popular',
                  ),
                ),
                const Gap(4),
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
          Expanded(
            child: _buildCommentList(
              commentVM,
              currentUser,
              currentUserId,
              postAuthorId,
            ),
          ),
          const Divider(height: 1, color: StitchColors.outlineVariant),
          if (currentUserId > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: MentionSuggestionBox(
                controller: _commentController,
                currentUserId: currentUserId,
              ),
            ),
          if (_replyToUsername != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.75),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Membalas @$_replyToUsername',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: StitchColors.secondaryContainer,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: _cancelReply,
                    borderRadius: BorderRadius.circular(999),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Batal',
                            style: TextStyle(
                              fontSize: 12,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                          Gap(2),
                          Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: StitchColors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
                    radius: 16,
                    imageUrl: currentUser?.fullAvatarUrl,
                    displayName: currentUser?.name,
                    fontSize: 12,
                  ),
                  const Gap(10),
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      focusNode: _inputFocusNode,
                      readOnly: currentUser == null,
                      onTap: currentUser == null
                          ? () => _redirectToLogin(
                                'Silakan login untuk menambahkan komentar.',
                              )
                          : null,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(
                        color: StitchColors.onSurface,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        hintText: _replyToUsername != null
                            ? 'Tulis balasan untuk @$_replyToUsername...'
                            : (currentUser != null
                                ? 'Tambahkan komentar sebagai @${currentUser.username}...'
                                : 'Login untuk menulis komentar...'),
                        hintStyle: const TextStyle(
                          fontSize: 12.5,
                          color: StitchColors.onSurfaceVariant,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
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

  Widget _buildSortChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? StitchColors.secondaryContainer.withValues(alpha: 0.2)
              : StitchColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? StitchColors.secondaryContainer
                : StitchColors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected
                ? StitchColors.secondaryContainer
                : StitchColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildCommentList(
    CommentViewModel vm,
    UserModel? currentUser,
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
                textAlign: TextAlign.center,
                style: const TextStyle(color: StitchColors.error),
              ),
              const Gap(8),
              ElevatedButton(
                onPressed: () => vm.fetchComments(
                  widget.post.id,
                  currentUserId: currentUserId > 0 ? currentUserId : null,
                ),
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

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      itemCount: vm.comments.length,
      itemBuilder: (context, index) {
        final parent = vm.comments[index];
        final visibleReplies = vm.visibleRepliesFor(parent);
        final hiddenCount = vm.hiddenReplyCountFor(parent);
        final isExpanded = vm.isRepliesExpanded(parent.id);
        final isLoadingReplies = vm.isLoadingReplies(parent.id);
        final hasMore = vm.hasMoreReplies(parent.id);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCommentRow(
                comment: parent,
                currentUser: currentUser,
                currentUserId: currentUserId,
                postAuthorId: postAuthorId,
                isReply: false,
              ),
              if (visibleReplies.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 40, top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final reply in visibleReplies)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _buildCommentRow(
                            comment: reply,
                            currentUser: currentUser,
                            currentUserId: currentUserId,
                            postAuthorId: postAuthorId,
                            isReply: true,
                          ),
                        ),
                    ],
                  ),
                ),
              if (parent.replyCount > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 40, top: 2),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (isLoadingReplies)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 4),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: StitchColors.secondaryContainer,
                            ),
                          ),
                        )
                      else if (!isExpanded && hiddenCount > 0)
                        InkWell(
                          onTap: () => vm.loadReplies(
                            parent.id,
                            currentUserId:
                                currentUserId > 0 ? currentUserId : null,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 20,
                                  height: 1,
                                  color: StitchColors.outlineVariant,
                                ),
                                const Gap(8),
                                Flexible(
                                  child: Text(
                                    'Lihat $hiddenCount balasan lainnya',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: StitchColors.secondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (isExpanded && hasMore)
                        InkWell(
                          onTap: () => vm.loadReplies(
                            parent.id,
                            currentUserId:
                                currentUserId > 0 ? currentUserId : null,
                            loadMore: true,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Lihat $hiddenCount balasan lainnya',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: StitchColors.secondaryContainer,
                              ),
                            ),
                          ),
                        ),
                      if (isExpanded && !isLoadingReplies)
                        InkWell(
                          onTap: () => vm.collapseReplies(parent.id),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Sembunyikan balasan',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: StitchColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommentRow({
    required CommentModel comment,
    required UserModel? currentUser,
    required int currentUserId,
    required int postAuthorId,
    required bool isReply,
  }) {
    final isMyComment = currentUserId > 0 && comment.userId == currentUserId;
    final authorName = isMyComment && currentUser != null
        ? currentUser.name
        : (comment.author?.name ?? 'Anonim');
    final username = isMyComment && currentUser != null
        ? currentUser.username
        : (comment.author?.username ?? 'user');
    final avatarUrl = isMyComment && currentUser != null
        ? currentUser.fullAvatarUrl
        : (comment.author?.fullAvatarUrl ?? '');
    final canDelete = currentUserId > 0 &&
        (currentUserId == comment.userId || currentUserId == postAuthorId);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            final targetId = comment.author?.id ?? comment.userId;
            if (targetId > 0) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileView(userId: targetId),
                ),
              );
            }
          },
          child: UserAvatar(
            radius: isReply ? 13 : 16,
            imageUrl: avatarUrl,
            displayName: authorName,
            fontSize: isReply ? 10 : 12,
          ),
        ),
        const Gap(10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  Text(
                    '@$username',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.primary,
                    ),
                  ),
                  if (comment.isCreator)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: StitchColors.secondaryContainer
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: StitchColors.secondaryContainer
                              .withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Text(
                        'Pembuat',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: StitchColors.secondaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
              const Gap(2),
              MentionText(
                prefixText: (isReply &&
                        comment.replyToUsername != null &&
                        comment.replyToUsername!.isNotEmpty)
                    ? '@${comment.replyToUsername} '
                    : null,
                prefixStyle: const TextStyle(
                  fontSize: 13,
                  color: StitchColors.secondary,
                  fontWeight: FontWeight.w600,
                ),
                text: comment.text,
                style: const TextStyle(
                  fontSize: 13,
                  color: StitchColors.onSurface,
                  height: 1.35,
                ),
              ),
              const Gap(4),
              Wrap(
                spacing: 12,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _formatCompactTime(comment.createDate),
                    style: const TextStyle(
                      fontSize: 11,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                  InkWell(
                    onTap: () => _startReply(comment, username),
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        'Balas',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  if (canDelete)
                    InkWell(
                      onTap: () => _deleteComment(comment),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          'Hapus',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: StitchColors.error,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const Gap(6),
        InkWell(
          onTap: () => _handleToggleLike(comment),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  comment.likedByMe ? Icons.favorite : Icons.favorite_border,
                  size: 16,
                  color: comment.likedByMe
                      ? StitchColors.pinkAccent
                      : StitchColors.onSurfaceVariant,
                ),
                if (comment.likeCount > 0) ...[
                  const Gap(1),
                  Text(
                    '${comment.likeCount}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: comment.likedByMe
                          ? StitchColors.pinkAccent
                          : StitchColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
