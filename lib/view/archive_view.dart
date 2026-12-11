import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/story_model.dart';
import 'package:ziesocial/view/story_viewer_view.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/memory_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/feed_video_player.dart';
import 'package:ziesocial/widget/memory_card.dart';

class ArchiveView extends StatefulWidget {
  final int initialTabIndex;

  const ArchiveView({super.key, this.initialTabIndex = 0});

  @override
  State<ArchiveView> createState() => _ArchiveViewState();
}

class _ArchiveViewState extends State<ArchiveView>
    with SingleTickerProviderStateMixin {
  static const List<String> _monthShortId = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  late final TabController _tabController;

  List<StoryModel> _archivedStories = [];
  bool _isLoadingStories = false;
  String? _storiesError;

  List<PostModel> _archivedPosts = [];
  bool _isLoadingPosts = false;
  String? _postsError;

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
    final userId = _currentUserId;
    await Future.wait([
      _loadArchivedStories(),
      _loadArchivedPosts(),
      if (userId != null)
        context.read<MemoryViewModel>().fetchTodayMemories(userId: userId),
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

  String _dateKey(String rawDate) {
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate.split(' ').first;
    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    return '${parsed.year}-$m-$d';
  }

  ({String day, String month}) _dateBadgeParts(String rawDate) {
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) {
      return (day: '?', month: '');
    }
    return (
      day: '${parsed.day}',
      month: _monthShortId[(parsed.month - 1).clamp(0, 11)],
    );
  }

  Future<void> _openStoryArchiveViewer(int index) async {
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

    await Navigator.of(context, rootNavigator: true).push(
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

    if (mounted) {
      await _loadArchivedStories();
    }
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

  void _openArchivedPostDetail(PostModel post) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: StitchColors.surfaceContainer,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            bottom: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                18,
                12,
                18,
                ShellLayoutMetrics.modalBottomPadding(ctx),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: StitchColors.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  if (post.isVideoPost && post.fullImageUrl.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: FeedVideoPlayer(
                          playerId: 'archive_post_${post.id}',
                          videoUrl: post.media.isNotEmpty
                              ? post.media.first.fullUrl
                              : post.fullImageUrl,
                          isActiveSlide: true,
                        ),
                      ),
                    )
                  else if (post.fullImageUrl.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: Image.network(
                          post.fullImageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.fallback,
                          errorBuilder: (_, _, _) => Container(
                            height: 180,
                            color: StitchColors.surfaceContainerLowest,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.broken_image_outlined,
                              color: StitchColors.outline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const Gap(14),
                  Text(
                    post.caption.isNotEmpty ? post.caption : '(Tanpa caption)',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: StitchColors.onSurface,
                    ),
                  ),
                  const Gap(6),
                  Text(
                    'Diposting: ${post.createDate}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                  if (post.archivedAt != null && post.archivedAt!.isNotEmpty)
                    Text(
                      'Diarsipkan: ${post.archivedAt}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StitchColors.secondary,
                      ),
                    ),
                  const Gap(8),
                  Row(
                    children: [
                      const Icon(
                        Icons.favorite_outline,
                        size: 15,
                        color: StitchColors.pinkAccent,
                      ),
                      const Gap(4),
                      Text(
                        '${post.likeCount} suka',
                        style: const TextStyle(
                          fontSize: 12,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                      const Gap(14),
                      const Icon(
                        Icons.mode_comment_outlined,
                        size: 15,
                        color: StitchColors.primary,
                      ),
                      const Gap(4),
                      Text(
                        '${post.commentCount} komentar',
                        style: const TextStyle(
                          fontSize: 12,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const Gap(16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _restorePost(post);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: StitchColors.secondaryContainer,
                            foregroundColor: StitchColors.onSecondaryContainer,
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.unarchive_outlined, size: 17),
                          label: const Text(
                            'Kembalikan ke profil',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const Gap(10),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _deletePostPermanently(post);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: StitchColors.error,
                          side: BorderSide(
                            color: StitchColors.error.withValues(alpha: 0.5),
                          ),
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon:
                            const Icon(Icons.delete_forever_outlined, size: 17),
                        label: const Text(
                          'Hapus permanen',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final memoryVM = context.watch<MemoryViewModel>();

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
            _buildStoriesTab(memoryVM),
            _buildPostsTab(memoryVM),
          ],
        ),
      ),
    );
  }

  Widget _buildDateBadge(String rawDate) {
    final parts = _dateBadgeParts(rawDate);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            parts.day,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
          if (parts.month.isNotEmpty)
            Text(
              parts.month,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStoriesTab(MemoryViewModel memoryVM) {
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

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: _loadAllArchives,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: StitchColors.surfaceContainer
                          .withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color:
                            StitchColors.outlineVariant.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 18,
                          color: StitchColors.secondaryContainer,
                        ),
                        Gap(10),
                        Expanded(
                          child: Text(
                            'Story otomatis tersimpan di arsip setelah 24 jam meskipun tidak diarsipkan manual.',
                            style: TextStyle(
                              fontSize: 12,
                              color: StitchColors.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_archivedStories.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: _buildEmptyArchiveState(
                      icon: Icons.history_toggle_off_rounded,
                      title: 'Belum ada arsip',
                      subtitle:
                          'Story yang Anda arsipkan atau sudah melewati 24 jam akan tampil di sini.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 9 / 16,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final story = _archivedStories[index];
                        final currentKey = _dateKey(story.createdAt);
                        final isFirstOfDate = index == 0 ||
                            _dateKey(_archivedStories[index - 1].createdAt) !=
                                currentKey;

                        return GestureDetector(
                          onTap: () => _openStoryArchiveViewer(index),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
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
                                    Container(
                                      color: StitchColors.surfaceContainer,
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.play_circle_fill_rounded,
                                        size: 36,
                                        color: Colors.white,
                                      ),
                                    ),
                                  IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.black
                                                .withValues(alpha: 0.35),
                                            Colors.transparent,
                                            Colors.black
                                                .withValues(alpha: 0.45),
                                          ],
                                          stops: const [0.0, 0.45, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (isFirstOfDate)
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: _buildDateBadge(story.createdAt),
                                    ),
                                  if (story.isVideo)
                                    Positioned(
                                      bottom: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.72),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.play_arrow_rounded,
                                              size: 12,
                                              color: Colors.white,
                                            ),
                                            Gap(2),
                                            Text(
                                              '0:15',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (!story.isExpired)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: StitchColors.secondaryContainer
                                              .withValues(alpha: 0.9),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          story.remainingTimeLabel,
                                          style: const TextStyle(
                                            color: StitchColors
                                                .onSecondaryContainer,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Positioned(
                                      bottom: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.72),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          'Lewat 24 jam',
                                          style: TextStyle(
                                            color: StitchColors
                                                .onSurfaceVariant,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                      childCount: _archivedStories.length,
                    ),
                  ),
                ),
              if (memoryVM.hasMemories)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(left: 4, bottom: 8),
                          child: Text(
                            'Kenangan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.onSurface,
                            ),
                          ),
                        ),
                        MemoryCard(
                          items: memoryVM.allItems,
                          onShared: _loadAllArchives,
                        ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: ShellLayoutMetrics.contentBottomPadding(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostsTab(MemoryViewModel memoryVM) {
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

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: _loadAllArchives,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (_archivedPosts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: _buildEmptyArchiveState(
                      icon: Icons.archive_outlined,
                      title: 'Belum ada arsip',
                      subtitle:
                          'Postingan yang Anda arsipkan hanya dapat dilihat oleh Anda dan dapat dikembalikan kapan saja.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1.0,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final post = _archivedPosts[index];
                        final currentKey = _dateKey(post.createDate);
                        final isFirstOfDate = index == 0 ||
                            _dateKey(_archivedPosts[index - 1].createDate) !=
                                currentKey;
                        final isVideo =
                            post.mediaType.toLowerCase() == 'video';

                        return GestureDetector(
                          onTap: () => _openArchivedPostDetail(post),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              color: StitchColors.surfaceContainerLowest,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (isVideo)
                                    Container(
                                      color: StitchColors.surfaceContainer,
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.play_circle_fill_rounded,
                                        size: 34,
                                        color: Colors.white,
                                      ),
                                    )
                                  else if (post.fullImageUrl.isNotEmpty)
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
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Text(
                                          post.caption,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color:
                                                StitchColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (isFirstOfDate)
                                    Positioned(
                                      top: 6,
                                      left: 6,
                                      child: _buildDateBadge(post.createDate),
                                    ),
                                  if (isVideo)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.7),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  else if (post.slideCount > 1)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.7),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.collections_outlined,
                                              size: 11,
                                              color: Colors.white,
                                            ),
                                            const Gap(2),
                                            Text(
                                              '${post.slideCount}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                      childCount: _archivedPosts.length,
                    ),
                  ),
                ),
              if (memoryVM.hasMemories)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(left: 4, bottom: 8),
                          child: Text(
                            'Kenangan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.onSurface,
                            ),
                          ),
                        ),
                        MemoryCard(
                          items: memoryVM.allItems,
                          onShared: _loadAllArchives,
                        ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: ShellLayoutMetrics.contentBottomPadding(context),
                ),
              ),
            ],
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
        padding: const EdgeInsets.symmetric(horizontal: 28),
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
