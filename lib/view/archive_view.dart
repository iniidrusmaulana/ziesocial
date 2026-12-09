import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/story_model.dart';
import 'package:ziesocial/view/story_viewer_view.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';

class ArchiveView extends StatefulWidget {
  final int initialTabIndex;

  const ArchiveView({super.key, this.initialTabIndex = 0});

  @override
  State<ArchiveView> createState() => _ArchiveViewState();
}

class _ArchiveViewState extends State<ArchiveView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  List<StoryModel> _archivedStories = [];
  bool _isLoadingStories = false;
  String? _storiesError;

  List<PostModel> _archivedPosts = [];
  bool _isLoadingPosts = false;
  String? _postsError;

  final Set<int> _busyStoryIds = {};
  final Set<int> _busyPostIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        if (_tabController.index == 0) {
          _loadArchivedStories();
        } else {
          _loadArchivedPosts();
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAllArchives();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int? get _currentUserId {
    final user = context.read<LoginViewModel>().user;
    if (user == null) return null;
    final id = int.tryParse(user.id);
    return (id != null && id > 0) ? id : null;
  }

  Future<void> _loadAllArchives() async {
    await Future.wait([
      _loadArchivedStories(),
      _loadArchivedPosts(),
    ]);
  }

  Future<void> _loadArchivedStories() async {
    final userId = _currentUserId;
    if (userId == null) return;

    if (mounted) {
      setState(() {
        _isLoadingStories = true;
        _storiesError = null;
      });
    }

    try {
      final items = await context
          .read<StoryViewModel>()
          .fetchArchivedStories(userId: userId);
      if (mounted) {
        setState(() {
          _archivedStories = items;
          _isLoadingStories = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _storiesError = e.toString().replaceFirst('Exception: ', '');
          _isLoadingStories = false;
        });
      }
    }
  }

  Future<void> _loadArchivedPosts() async {
    final userId = _currentUserId;
    if (userId == null) return;

    if (mounted) {
      setState(() {
        _isLoadingPosts = true;
        _postsError = null;
      });
    }

    try {
      final items = await context
          .read<PostViewModel>()
          .fetchArchivedPosts(userId: userId);
      if (mounted) {
        setState(() {
          _archivedPosts = items;
          _isLoadingPosts = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _postsError = e.toString().replaceFirst('Exception: ', '');
          _isLoadingPosts = false;
        });
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? StitchColors.errorContainer
            : StitchColors.surfaceContainerHigh,
        content: Text(
          message,
          style: TextStyle(
            color: isError ? StitchColors.error : StitchColors.onSurface,
          ),
        ),
      ),
    );
  }

  Future<void> _restorePost(PostModel post) async {
    final userId = _currentUserId;
    if (userId == null || _busyPostIds.contains(post.id)) return;

    setState(() => _busyPostIds.add(post.id));
    final postVM = context.read<PostViewModel>();
    final success = await postVM.restorePost(userId: userId, postId: post.id);
    if (!mounted) return;
    setState(() => _busyPostIds.remove(post.id));

    if (success) {
      _showSnackBar('Postingan dikembalikan ke profil.');
      await _loadArchivedPosts();
    } else {
      _showSnackBar(
        postVM.errorMessage ?? 'Gagal mengembalikan postingan.',
        isError: true,
      );
    }
  }

  Future<void> _deletePostPermanently(PostModel post) async {
    final userId = _currentUserId;
    if (userId == null || _busyPostIds.contains(post.id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: const Text(
          'Hapus Permanen',
          style: TextStyle(color: StitchColors.onSurface),
        ),
        content: const Text(
          'Postingan yang dihapus permanen tidak dapat dikembalikan lagi. Lanjutkan?',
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
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyPostIds.add(post.id));
    final postVM = context.read<PostViewModel>();
    final success = await postVM.deletePost(userId: userId, postId: post.id);
    if (!mounted) return;
    setState(() => _busyPostIds.remove(post.id));

    if (success) {
      _showSnackBar('Postingan dihapus permanen.');
      await _loadArchivedPosts();
    } else {
      _showSnackBar(
        postVM.errorMessage ?? 'Gagal menghapus postingan.',
        isError: true,
      );
    }
  }

  Future<void> _restoreStory(StoryModel story) async {
    final userId = _currentUserId;
    if (userId == null || _busyStoryIds.contains(story.id)) return;

    setState(() => _busyStoryIds.add(story.id));
    final storyVM = context.read<StoryViewModel>();
    final success = await storyVM.restoreStory(
      storyId: story.id,
      userId: userId,
    );
    if (!mounted) return;
    setState(() => _busyStoryIds.remove(story.id));

    if (success) {
      _showSnackBar('Story dikembalikan ke story aktif.');
      await _loadArchivedStories();
    } else {
      _showSnackBar(
        storyVM.errorMessage ??
            'Story sudah lewat 24 jam dan tidak bisa dikembalikan.',
        isError: true,
      );
      await _loadArchivedStories();
    }
  }

  Future<void> _deleteStory(StoryModel story) async {
    final userId = _currentUserId;
    if (userId == null || _busyStoryIds.contains(story.id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: const Text(
          'Hapus Story',
          style: TextStyle(color: StitchColors.onSurface),
        ),
        content: const Text(
          'Story akan dihapus dari Arsip Anda. Lanjutkan?',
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

    if (confirmed != true || !mounted) return;

    setState(() => _busyStoryIds.add(story.id));
    final storyVM = context.read<StoryViewModel>();
    final success = await storyVM.deleteStory(
      storyId: story.id,
      userId: userId,
    );
    if (!mounted) return;
    setState(() => _busyStoryIds.remove(story.id));

    if (success) {
      _showSnackBar('Story berhasil dihapus.');
      await _loadArchivedStories();
    } else {
      _showSnackBar(
        storyVM.errorMessage ?? 'Gagal menghapus story.',
        isError: true,
      );
    }
  }

  void _openStoryPreview(int index) {
    final user = context.read<LoginViewModel>().user;
    if (user == null || _archivedStories.isEmpty) return;

    final group = StoryGroupModel(
      user: AuthorModel(
        id: int.tryParse(user.id) ?? 0,
        username: user.username,
        name: user.name,
        avatar: user.avatar,
      ),
      stories: _archivedStories,
    );

    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.storyViewer),
        builder: (_) => StoryViewerView(
          groups: [group],
          initialGroupIndex: 0,
          initialStoryIndex: index,
          isArchivePreview: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        elevation: 0,
        title: const Text(
          'Arsip',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 21),
            tooltip: 'Muat ulang',
            onPressed: _loadAllArchives,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: StitchColors.secondaryContainer,
          labelColor: StitchColors.secondaryContainer,
          unselectedLabelColor: StitchColors.onSurfaceVariant,
          tabs: const [
            Tab(
              icon: Icon(Icons.auto_stories_outlined, size: 18),
              text: 'Story',
            ),
            Tab(
              icon: Icon(Icons.photo_library_outlined, size: 18),
              text: 'Postingan',
            ),
          ],
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildStoriesTab(),
            _buildPostsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildStoriesTab() {
    if (_isLoadingStories && _archivedStories.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    if (_storiesError != null && _archivedStories.isEmpty) {
      return _buildErrorState(
        message: _storiesError!,
        onRetry: _loadArchivedStories,
      );
    }

    if (_archivedStories.isEmpty) {
      return RefreshIndicator(
        color: StitchColors.secondaryContainer,
        backgroundColor: StitchColors.surfaceContainerHigh,
        onRefresh: _loadArchivedStories,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.65,
              child: _buildEmptyArchiveState(
                icon: Icons.history_toggle_off_rounded,
                title: 'Belum ada arsip',
                subtitle:
                    'Story yang Anda arsipkan atau sudah melewati 24 jam akan tampil di sini.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: _loadArchivedStories,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              ShellLayoutMetrics.contentBottomPadding(context),
            ),
            itemCount: _archivedStories.length,
            separatorBuilder: (_, _) => const Gap(12),
            itemBuilder: (context, index) {
              final story = _archivedStories[index];
              final isBusy = _busyStoryIds.contains(story.id);
              final isExpired = story.isExpired;

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: StitchColors.surfaceContainer.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: StitchColors.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => _openStoryPreview(index),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 78,
                          height: 120,
                          color: StitchColors.surfaceContainerLowest,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (!story.isVideo &&
                                  story.fullMediaUrl.isNotEmpty)
                                Image.network(
                                  story.fullMediaUrl,
                                  fit: BoxFit.cover,
                                  webHtmlElementStrategy:
                                      WebHtmlElementStrategy.fallback,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.broken_image_outlined,
                                    color: StitchColors.outline,
                                  ),
                                )
                              else
                                const Center(
                                  child: Icon(
                                    Icons.play_circle_outline_rounded,
                                    size: 34,
                                    color: StitchColors.secondaryContainer,
                                  ),
                                ),
                              if (story.isVideo)
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.65),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.videocam,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Gap(14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isExpired
                                      ? StitchColors.surfaceContainerHigh
                                      : StitchColors.secondaryContainer
                                          .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  story.remainingTimeLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isExpired
                                        ? StitchColors.onSurfaceVariant
                                        : StitchColors.secondaryContainer,
                                  ),
                                ),
                              ),
                              const Gap(6),
                              if (story.isArchived && !isExpired)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: StitchColors.primary
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Diarsipkan',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: StitchColors.primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const Gap(8),
                          Text(
                            story.caption.isNotEmpty
                                ? story.caption
                                : 'Story tanpa caption',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: StitchColors.onSurface,
                            ),
                          ),
                          const Gap(4),
                          Text(
                            'Dibuat: ${story.createdAt}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                          const Gap(12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!isExpired)
                                ElevatedButton.icon(
                                  onPressed: isBusy
                                      ? null
                                      : () => _restoreStory(story),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        StitchColors.secondaryContainer,
                                    foregroundColor:
                                        StitchColors.onSecondaryContainer,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: isBusy
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: StitchColors
                                                .onSecondaryContainer,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.restore_rounded,
                                          size: 16,
                                        ),
                                  label: const Text(
                                    'Kembalikan ke story',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              else
                                OutlinedButton.icon(
                                  onPressed: null,
                                  style: OutlinedButton.styleFrom(
                                    disabledForegroundColor:
                                        StitchColors.onSurfaceVariant,
                                    side: BorderSide(
                                      color: StitchColors.outlineVariant
                                          .withValues(alpha: 0.4),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.schedule_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Sudah lewat 24 jam',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              OutlinedButton.icon(
                                onPressed:
                                    isBusy ? null : () => _deleteStory(story),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: StitchColors.error,
                                  side: BorderSide(
                                    color: StitchColors.error
                                        .withValues(alpha: 0.45),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Hapus',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPostsTab() {
    if (_isLoadingPosts && _archivedPosts.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    if (_postsError != null && _archivedPosts.isEmpty) {
      return _buildErrorState(
        message: _postsError!,
        onRetry: _loadArchivedPosts,
      );
    }

    if (_archivedPosts.isEmpty) {
      return RefreshIndicator(
        color: StitchColors.secondaryContainer,
        backgroundColor: StitchColors.surfaceContainerHigh,
        onRefresh: _loadArchivedPosts,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.65,
              child: _buildEmptyArchiveState(
                icon: Icons.archive_outlined,
                title: 'Belum ada arsip',
                subtitle:
                    'Postingan yang Anda arsipkan hanya dapat dilihat oleh Anda dan dapat dikembalikan kapan saja.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: _loadArchivedPosts,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              ShellLayoutMetrics.contentBottomPadding(context),
            ),
            itemCount: _archivedPosts.length,
            separatorBuilder: (_, _) => const Gap(12),
            itemBuilder: (context, index) {
              final post = _archivedPosts[index];
              final isBusy = _busyPostIds.contains(post.id);

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: StitchColors.surfaceContainer.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: StitchColors.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 88,
                            height: 88,
                            color: StitchColors.surfaceContainerLowest,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (post.fullImageUrl.isNotEmpty)
                                  Image.network(
                                    post.fullImageUrl,
                                    fit: BoxFit.cover,
                                    webHtmlElementStrategy:
                                        WebHtmlElementStrategy.fallback,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.broken_image_outlined,
                                      color: StitchColors.outline,
                                    ),
                                  )
                                else
                                  const Center(
                                    child: Icon(
                                      Icons.article_outlined,
                                      color: StitchColors.outline,
                                    ),
                                  ),
                                if (post.slideCount > 1)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '1/${post.slideCount}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const Gap(14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post.caption.isNotEmpty
                                    ? post.caption
                                    : '(Tanpa caption)',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: StitchColors.onSurface,
                                ),
                              ),
                              const Gap(6),
                              Text(
                                'Diposting: ${post.createDate}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: StitchColors.onSurfaceVariant,
                                ),
                              ),
                              if (post.archivedAt != null &&
                                  post.archivedAt!.isNotEmpty)
                                Text(
                                  'Diarsipkan: ${post.archivedAt}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: StitchColors.secondary,
                                  ),
                                ),
                              const Gap(6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.favorite_outline,
                                    size: 14,
                                    color: StitchColors.pinkAccent,
                                  ),
                                  const Gap(4),
                                  Text(
                                    '${post.likeCount}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: StitchColors.onSurfaceVariant,
                                    ),
                                  ),
                                  const Gap(12),
                                  const Icon(
                                    Icons.mode_comment_outlined,
                                    size: 14,
                                    color: StitchColors.primary,
                                  ),
                                  const Gap(4),
                                  Text(
                                    '${post.commentCount}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: StitchColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Gap(12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: isBusy ? null : () => _restorePost(post),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: StitchColors.secondaryContainer,
                            foregroundColor: StitchColors.onSecondaryContainer,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: isBusy
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: StitchColors.onSecondaryContainer,
                                  ),
                                )
                              : const Icon(Icons.unarchive_outlined, size: 16),
                          label: const Text(
                            'Kembalikan ke profil',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: isBusy
                              ? null
                              : () => _deletePostPermanently(post),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: StitchColors.error,
                            side: BorderSide(
                              color: StitchColors.error.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.delete_forever_outlined,
                              size: 16),
                          label: const Text(
                            'Hapus permanen',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState({
    required String message,
    required VoidCallback onRetry,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          28,
          24,
          28,
          ShellLayoutMetrics.contentBottomPadding(context),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 52,
              color: StitchColors.error,
            ),
            const Gap(12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: StitchColors.onSurfaceVariant,
                fontSize: 13.5,
              ),
            ),
            const Gap(16),
            ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: StitchColors.secondaryContainer,
                foregroundColor: StitchColors.onSecondaryContainer,
              ),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyArchiveState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          28,
          24,
          28,
          ShellLayoutMetrics.contentBottomPadding(context),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: StitchColors.surfaceContainer.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: StitchColors.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: StitchColors.secondaryContainer),
                const Gap(14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: StitchColors.onSurface,
                  ),
                ),
                const Gap(8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: StitchColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
