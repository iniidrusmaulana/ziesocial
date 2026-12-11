import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/model/story_model.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/highlight_editor_sheet.dart';
import 'package:ziesocial/widget/mention_text.dart';
import 'package:ziesocial/widget/story_reshare_sheet.dart';
import 'package:ziesocial/widget/story_video_player.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class StoryViewerView extends StatefulWidget {
  final List<StoryGroupModel> groups;
  final int initialGroupIndex;
  final int initialStoryIndex;
  final bool isArchivePreview;

  const StoryViewerView({
    super.key,
    required this.groups,
    this.initialGroupIndex = 0,
    this.initialStoryIndex = 0,
    this.isArchivePreview = false,
  });

  @override
  State<StoryViewerView> createState() => _StoryViewerViewState();
}

class _StoryViewerViewState extends State<StoryViewerView>
    with SingleTickerProviderStateMixin {
  static const Duration _imageStoryDuration = Duration(seconds: 5);
  static const Duration _defaultVideoStoryDuration = Duration(seconds: 15);

  late List<StoryGroupModel> _groups;
  late int _groupIndex;
  late int _storyIndex;
  late AnimationController _progressController;

  bool _isPaused = false;
  bool _isActionBusy = false;
  double _dragOffsetY = 0.0;

  StoryGroupModel get _currentGroup => _groups[_groupIndex];
  StoryModel get _currentStory => _currentGroup.stories[_storyIndex];

  @override
  void initState() {
    super.initState();
    _groups = widget.groups
        .map((g) => g.copyWith(stories: List<StoryModel>.from(g.stories)))
        .where((g) => g.stories.isNotEmpty)
        .toList();
    _groupIndex = widget.initialGroupIndex.clamp(
      0,
      _groups.isEmpty ? 0 : _groups.length - 1,
    );
    _storyIndex = _groups.isEmpty
        ? 0
        : widget.initialStoryIndex.clamp(
            0,
            _groups[_groupIndex].stories.length - 1,
          );

    _progressController = AnimationController(
      vsync: this,
      duration: _imageStoryDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _nextStory();
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_groups.isEmpty) {
        Navigator.pop(context);
        return;
      }
      _startCurrentStory();
    });
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  void _startCurrentStory() {
    if (!mounted || _groups.isEmpty) return;
    _progressController.stop();
    _progressController.duration = _currentStory.isVideo
        ? _defaultVideoStoryDuration
        : _imageStoryDuration;
    _progressController.value = 0.0;
    if (!_isPaused) {
      _progressController.forward();
    }

    if (!widget.isArchivePreview) {
      final user = context.read<LoginViewModel>().user;
      final viewerId = user != null ? int.tryParse(user.id) : null;
      context.read<StoryViewModel>().markStoryViewed(
            storyId: _currentStory.id,
            viewerId: viewerId,
          );
    }
  }

  void _syncVideoDuration(Duration duration) {
    if (!mounted || !_currentStory.isVideo) return;
    final clampedMs = duration.inMilliseconds.clamp(1000, 60000);
    final newDuration = Duration(milliseconds: clampedMs);
    if (_progressController.duration == newDuration) return;
    final currentProgress = _progressController.value;
    _progressController.duration = newDuration;
    if (!_isPaused && currentProgress < 1.0) {
      _progressController.forward(from: currentProgress);
    }
  }

  void _pause() {
    if (_isPaused) return;
    setState(() => _isPaused = true);
    _progressController.stop();
  }

  void _resume() {
    if (!_isPaused || _isActionBusy) return;
    setState(() => _isPaused = false);
    if (_progressController.value < 1.0) {
      _progressController.forward();
    }
  }

  void _nextStory() {
    if (_groups.isEmpty) {
      Navigator.pop(context);
      return;
    }

    if (_storyIndex + 1 < _currentGroup.stories.length) {
      setState(() => _storyIndex++);
      _startCurrentStory();
    } else if (_groupIndex + 1 < _groups.length) {
      setState(() {
        _groupIndex++;
        _storyIndex = 0;
      });
      _startCurrentStory();
    } else {
      Navigator.pop(context);
    }
  }

  void _previousStory() {
    if (_groups.isEmpty) {
      Navigator.pop(context);
      return;
    }

    if (_storyIndex > 0) {
      setState(() => _storyIndex--);
      _startCurrentStory();
    } else if (_groupIndex > 0) {
      setState(() {
        _groupIndex--;
        _storyIndex = _groups[_groupIndex].stories.length - 1;
      });
      _startCurrentStory();
    } else {
      _startCurrentStory();
    }
  }

  Future<void> _handleArchiveStory() async {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (currentUserId <= 0 || _isActionBusy) return;

    _pause();
    setState(() => _isActionBusy = true);

    final storyId = _currentStory.id;
    final storyVM = context.read<StoryViewModel>();
    final success = await storyVM.archiveStory(
      storyId: storyId,
      userId: currentUserId,
    );

    if (!mounted) return;
    setState(() => _isActionBusy = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Story berhasil diarsipkan.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      _removeCurrentStoryFromViewer();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            storyVM.errorMessage ?? 'Gagal mengarsipkan story.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
      _resume();
    }
  }

  Future<void> _handleDeleteStory() async {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (currentUserId <= 0 || _isActionBusy) return;

    _pause();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: const Text(
          'Hapus Story',
          style: TextStyle(color: StitchColors.onSurface),
        ),
        content: const Text(
          'Apakah Anda yakin ingin menghapus story ini?',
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

    if (!mounted) return;
    if (confirmed != true) {
      _resume();
      return;
    }

    setState(() => _isActionBusy = true);
    final storyId = _currentStory.id;
    final storyVM = context.read<StoryViewModel>();
    final success = await storyVM.deleteStory(
      storyId: storyId,
      userId: currentUserId,
    );

    if (!mounted) return;
    setState(() => _isActionBusy = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Story berhasil dihapus.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      _removeCurrentStoryFromViewer();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            storyVM.errorMessage ?? 'Gagal menghapus story.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
      _resume();
    }
  }

  Future<void> _handleRestoreFromArchive() async {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (currentUserId <= 0 || _isActionBusy || _currentStory.isExpired) return;

    _pause();
    setState(() => _isActionBusy = true);

    final storyId = _currentStory.id;
    final storyVM = context.read<StoryViewModel>();
    final success = await storyVM.restoreStory(
      storyId: storyId,
      userId: currentUserId,
    );

    if (!mounted) return;
    setState(() => _isActionBusy = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Story dikembalikan ke story aktif.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      _removeCurrentStoryFromViewer();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            storyVM.errorMessage ??
                'Story sudah lewat 24 jam dan tidak bisa dikembalikan.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
      _resume();
    }
  }

  void _removeCurrentStoryFromViewer() {
    final currentList = List<StoryModel>.from(_currentGroup.stories);
    currentList.removeAt(_storyIndex);

    if (currentList.isEmpty) {
      _groups.removeAt(_groupIndex);
      if (_groups.isEmpty) {
        Navigator.pop(context, true);
        return;
      }
      if (_groupIndex >= _groups.length) {
        _groupIndex = _groups.length - 1;
      }
      _storyIndex = 0;
    } else {
      _groups[_groupIndex] = _currentGroup.copyWith(stories: currentList);
      if (_storyIndex >= currentList.length) {
        _storyIndex = currentList.length - 1;
      }
    }

    setState(() {
      _isPaused = false;
    });
    _startCurrentStory();
  }

  Future<void> _handleToggleReshare(bool newValue) async {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (currentUserId <= 0 || _isActionBusy) return;

    final storyVM = context.read<StoryViewModel>();
    final ok = await storyVM.toggleStoryReshare(
      storyId: _currentStory.id,
      userId: currentUserId,
      allowReshare: newValue,
    );
    if (!mounted) return;
    if (ok) {
      final stories = List<StoryModel>.from(_currentGroup.stories);
      stories[_storyIndex] = _currentStory.copyWith(allowReshare: newValue);
      setState(() {
        _groups[_groupIndex] = _currentGroup.copyWith(stories: stories);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            newValue
                ? 'Bagikan ulang oleh orang yang disebut diaktifkan.'
                : 'Bagikan ulang oleh orang yang disebut dinonaktifkan.',
            style: const TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
    }
  }

  Future<void> _handleReshareCurrentStory() async {
    final story = _currentStory;
    final group = _currentGroup;
    if (!story.canReshare || _isActionBusy) return;
    _pause();
    final ok = await StoryReshareSheet.show(
      context,
      storyId: story.id,
      sourceUsername: group.user.username,
      mediaUrl: story.mediaUrl,
      mediaType: story.mediaType,
      initialCaption: story.caption,
    );
    if (!mounted) return;
    if (ok) {
      final stories = List<StoryModel>.from(_currentGroup.stories);
      stories[_storyIndex] = story.copyWith(canReshare: false);
      setState(() {
        _groups[_groupIndex] = _currentGroup.copyWith(stories: stories);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Story berhasil ditambahkan ke Story Anda!',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
    }
    if (!_isActionBusy) _resume();
  }

  Future<void> _openUsernameProfile(String username) async {
    if (username.isEmpty || _isActionBusy) return;
    _pause();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileView(username: username),
      ),
    );
    if (mounted && !_isActionBusy) {
      _resume();
    }
  }

  Future<void> _handleAddToHighlight() async {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (currentUserId <= 0 || _isActionBusy) return;
    _pause();
    final ok = await HighlightEditorSheet.showAddStoryPicker(
      context,
      userId: currentUserId,
      story: _currentStory,
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Story berhasil ditambahkan ke Sorotan!',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
    }
    if (!_isActionBusy) _resume();
  }

  void _openStoryOptionsMenu() {
    _pause();
    final allowReshareNow = _currentStory.allowReshare;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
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
                SwitchListTile(
                  secondary: const Icon(
                    Icons.repeat_rounded,
                    color: StitchColors.secondary,
                  ),
                  activeThumbColor: StitchColors.secondaryContainer,
                  title: const Text(
                    'Izinkan dibagikan ulang',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  subtitle: const Text(
                    'Orang yang disebut bisa menambahkan ke story mereka',
                    style: TextStyle(
                      color: StitchColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  value: allowReshareNow,
                  onChanged: (val) {
                    Navigator.pop(ctx);
                    _handleToggleReshare(val);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.auto_awesome_outlined,
                    color: StitchColors.primary,
                  ),
                  title: const Text(
                    'Tambahkan ke Sorotan',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleAddToHighlight();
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
                    _handleArchiveStory();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: StitchColors.error,
                  ),
                  title: const Text(
                    'Hapus',
                    style: TextStyle(
                      color: StitchColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _handleDeleteStory();
                  },
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() {
      if (mounted && !_isActionBusy) {
        _resume();
      }
    });
  }

  String _formatViewerRelativeTime(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    final diff = DateTime.now().difference(parsed);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  Widget _buildStackedViewerAvatars(List<StoryViewerModel> viewers) {
    final shown = viewers.take(3).toList();
    if (shown.isEmpty) {
      return const Icon(
        Icons.visibility_outlined,
        size: 17,
        color: StitchColors.secondaryContainer,
      );
    }
    final width = 24.0 + (shown.length - 1) * 14.0;
    return SizedBox(
      width: width,
      height: 24,
      child: Stack(
        children: [
          for (int i = 0; i < shown.length; i++)
            Positioned(
              left: i * 14.0,
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(
                  color: Colors.black,
                  shape: BoxShape.circle,
                ),
                child: UserAvatar(
                  radius: 10.5,
                  imageUrl: shown[i].fullAvatarUrl,
                  displayName: shown[i].name.isNotEmpty
                      ? shown[i].name
                      : shown[i].username,
                  fontSize: 9,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openStoryViewersPanel({bool asDialog = false}) async {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    final story = _currentStory;
    if (currentUserId <= 0 || currentUserId != story.userId || _isActionBusy) {
      return;
    }

    _pause();
    final storyVM = context.read<StoryViewModel>();

    List<StoryViewerModel> loadedViewers = [];
    int totalCount = story.viewCount;
    int currentPage = 0;
    bool hasMore = false;
    bool isLoading = true;
    bool isLoadingMore = false;
    String? loadError;
    bool didInit = false;

    void syncViewerMeta(int total, List<StoryViewerModel> firstPage) {
      if (!mounted) return;
      final stories = List<StoryModel>.from(_currentGroup.stories);
      if (_storyIndex < stories.length && stories[_storyIndex].id == story.id) {
        stories[_storyIndex] = stories[_storyIndex].copyWith(
          viewCount: total,
          recentViewers: firstPage.take(3).toList(),
        );
        setState(() {
          _groups[_groupIndex] = _currentGroup.copyWith(stories: stories);
        });
      }
    }

    Widget buildViewerBody(
      BuildContext panelCtx,
      StateSetter setPanelState, {
      required bool isDesktopDialog,
    }) {
      Future<void> fetchPage(int page) async {
        try {
          if (page == 1) {
            setPanelState(() {
              isLoading = true;
              loadError = null;
            });
          } else {
            setPanelState(() {
              isLoadingMore = true;
            });
          }

          final res = await storyVM.fetchStoryViewersPage(
            storyId: story.id,
            userId: currentUserId,
            page: page,
            limit: 20,
          );
          if (!panelCtx.mounted) return;

          setPanelState(() {
            if (page == 1) {
              loadedViewers = List<StoryViewerModel>.from(res.viewers);
            } else {
              final existingIds = loadedViewers.map((e) => e.viewerId).toSet();
              for (final v in res.viewers) {
                if (!existingIds.contains(v.viewerId)) {
                  loadedViewers.add(v);
                }
              }
            }
            totalCount = res.total;
            currentPage = page;
            hasMore = res.hasMore;
            isLoading = false;
            isLoadingMore = false;
          });
          if (page == 1) {
            syncViewerMeta(res.total, loadedViewers);
          }
        } catch (e) {
          if (!panelCtx.mounted) return;
          setPanelState(() {
            loadError = e.toString().replaceFirst('Exception: ', '');
            isLoading = false;
            isLoadingMore = false;
          });
        }
      }

      if (!didInit) {
        didInit = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => fetchPage(1));
      }

      return Column(
        children: [
          if (!isDesktopDialog)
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
            padding: EdgeInsets.fromLTRB(
              18,
              isDesktopDialog ? 14 : 4,
              12,
              8,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.visibility_outlined,
                  size: 20,
                  color: StitchColors.secondaryContainer,
                ),
                const Gap(8),
                Expanded(
                  child: Text(
                    'Dilihat oleh $totalCount',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: StitchColors.onSurfaceVariant,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(panelCtx),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: StitchColors.outlineVariant),
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: StitchColors.secondaryContainer,
                    ),
                  )
                : (loadError != null && loadedViewers.isEmpty)
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                loadError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: StitchColors.error,
                                  fontSize: 13,
                                ),
                              ),
                              const Gap(12),
                              ElevatedButton(
                                onPressed: () => fetchPage(1),
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : loadedViewers.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.visibility_off_outlined,
                                    size: 44,
                                    color: StitchColors.onSurfaceVariant,
                                  ),
                                  Gap(10),
                                  Text(
                                    'Belum ada yang melihat',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: StitchColors.onSurface,
                                    ),
                                  ),
                                  Gap(4),
                                  Text(
                                    'Pengguna lain yang membuka story Anda akan muncul di sini.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: StitchColors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            itemCount:
                                loadedViewers.length + (hasMore ? 1 : 0),
                            separatorBuilder: (_, _) => const Divider(
                              height: 1,
                              color: StitchColors.outlineVariant,
                            ),
                            itemBuilder: (_, idx) {
                              if (idx >= loadedViewers.length) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Center(
                                    child: isLoadingMore
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: StitchColors
                                                  .secondaryContainer,
                                            ),
                                          )
                                        : TextButton(
                                            onPressed: () =>
                                                fetchPage(currentPage + 1),
                                            child: const Text(
                                              'Muat lebih banyak',
                                              style: TextStyle(
                                                color: StitchColors
                                                    .secondaryContainer,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                  ),
                                );
                              }

                              final viewer = loadedViewers[idx];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                onTap: () =>
                                    Navigator.pop(panelCtx, viewer.viewerId),
                                leading: UserAvatar(
                                  radius: 20,
                                  imageUrl: viewer.fullAvatarUrl,
                                  displayName: viewer.name,
                                  fontSize: 13,
                                ),
                                title: Text(
                                  viewer.name.isNotEmpty
                                      ? viewer.name
                                      : '@${viewer.username}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: StitchColors.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  '@${viewer.username}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: StitchColors.secondary,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: Text(
                                  _formatViewerRelativeTime(viewer.viewedAt),
                                  style: const TextStyle(
                                    color: StitchColors.onSurfaceVariant,
                                    fontSize: 11.5,
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      );
    }

    int? selectedProfileId;
    if (asDialog) {
      selectedProfileId = await showDialog<int>(
        context: context,
        builder: (dialogCtx) {
          return Dialog(
            backgroundColor: StitchColors.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 440,
                maxHeight: 540,
              ),
              child: StatefulBuilder(
                builder: (panelCtx, setPanelState) => buildViewerBody(
                  panelCtx,
                  setPanelState,
                  isDesktopDialog: true,
                ),
              ),
            ),
          );
        },
      );
    } else {
      selectedProfileId = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          return StatefulBuilder(
            builder: (panelCtx, setPanelState) {
              return Container(
                height: MediaQuery.of(panelCtx).size.height * 0.62,
                decoration: const BoxDecoration(
                  color: StitchColors.surfaceContainer,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: buildViewerBody(
                  panelCtx,
                  setPanelState,
                  isDesktopDialog: false,
                ),
              );
            },
          );
        },
      );
    }

    if (!mounted) return;
    if (selectedProfileId != null && selectedProfileId > 0) {
      await _openAuthorProfile(selectedProfileId);
    } else if (!_isActionBusy) {
      _resume();
    }
  }

  Future<void> _openAuthorProfile(int authorId) async {
    if (authorId <= 0 || _isActionBusy) return;
    _pause();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileView(userId: authorId),
      ),
    );
    if (mounted && !_isActionBusy) {
      _resume();
    }
  }

  String _formatRelativeTime(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return dateStr;
    final diff = DateTime.now().difference(parsed);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}j';
    return '${diff.inDays}h';
  }

  @override
  Widget build(BuildContext context) {
    if (_groups.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }

    final currentUser = context.watch<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) ?? 0 : 0;
    final group = _currentGroup;
    final story = _currentStory;
    final isOwner = currentUserId > 0 && currentUserId == story.userId;
    final isDesktop = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragUpdate: (details) {
          if (details.delta.dy > 0 || _dragOffsetY > 0) {
            setState(() {
              _dragOffsetY = (_dragOffsetY + details.delta.dy).clamp(0.0, 260.0);
            });
          }
        },
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (_dragOffsetY > 90 || velocity > 550) {
            Navigator.pop(context);
          } else {
            setState(() => _dragOffsetY = 0.0);
            if (isOwner && velocity < -400) {
              _openStoryViewersPanel(asDialog: isDesktop);
            }
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dragOffsetY),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Media Layer
                      Container(
                        color: StitchColors.surfaceContainerLowest,
                        child: story.isVideo
                            ? StoryVideoPlayer(
                                videoUrl: story.fullMediaUrl,
                                isPaused: _isPaused,
                                loop: false,
                                onDurationLoaded: _syncVideoDuration,
                                onEnded: () {
                                  if (mounted && !_isPaused && !_isActionBusy) {
                                    _nextStory();
                                  }
                                },
                              )
                            : Image.network(
                                story.fullMediaUrl,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                webHtmlElementStrategy:
                                    WebHtmlElementStrategy.fallback,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return const Center(
                                    child: CircularProgressIndicator(
                                      color: StitchColors.secondaryContainer,
                                    ),
                                  );
                                },
                                errorBuilder: (_, _, _) => const Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.broken_image_outlined,
                                        size: 48,
                                        color: StitchColors.outline,
                                      ),
                                      Gap(8),
                                      Text(
                                        'Gagal memuat media story',
                                        style: TextStyle(
                                          color: StitchColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),

                      // Top and Bottom Scrims
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.65),
                                Colors.transparent,
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.65),
                              ],
                              stops: const [0.0, 0.22, 0.72, 1.0],
                            ),
                          ),
                        ),
                      ),

                      // Tap Left / Right & Hold to Pause Overlay
                      Positioned.fill(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTapUp: (details) {
                                if (_isActionBusy) return;
                                final dx = details.localPosition.dx;
                                if (dx < constraints.maxWidth * 0.33) {
                                  _previousStory();
                                } else {
                                  _nextStory();
                                }
                              },
                              onLongPressStart: (_) => _pause(),
                              onLongPressEnd: (_) => _resume(),
                              onLongPressCancel: _resume,
                            );
                          },
                        ),
                      ),

                      // Top Progress Bars & Header
                      Positioned(
                        top: 10,
                        left: 12,
                        right: 12,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedBuilder(
                              animation: _progressController,
                              builder: (_, _) {
                                return Row(
                                  children: List.generate(
                                    group.stories.length,
                                    (index) {
                                      double value = 0.0;
                                      if (index < _storyIndex) {
                                        value = 1.0;
                                      } else if (index == _storyIndex) {
                                        value = _progressController.value;
                                      }
                                      return Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            child: LinearProgressIndicator(
                                              value: value,
                                              minHeight: 3,
                                              backgroundColor: Colors.white
                                                  .withValues(alpha: 0.32),
                                              valueColor:
                                                  const AlwaysStoppedAnimation<
                                                      Color>(Colors.white),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                            const Gap(12),
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () =>
                                        _openAuthorProfile(group.user.id),
                                    behavior: HitTestBehavior.opaque,
                                    child: Row(
                                      children: [
                                        UserAvatar(
                                          radius: 18,
                                          imageUrl: group.user.fullAvatarUrl,
                                          displayName: group.user.name,
                                          fontSize: 13,
                                        ),
                                        const Gap(10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                group.user.username.isNotEmpty
                                                    ? '@${group.user.username}'
                                                    : group.user.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              Text(
                                                _formatRelativeTime(
                                                  story.createdAt,
                                                ),
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.78),
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (isOwner && !widget.isArchivePreview)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.more_vert_rounded,
                                      color: Colors.white,
                                    ),
                                    tooltip: 'Opsi Story',
                                    onPressed: _isActionBusy
                                        ? null
                                        : _openStoryOptionsMenu,
                                  ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                  ),
                                  tooltip: 'Tutup',
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ],
                            ),
                            if (story.sourceUser != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: GestureDetector(
                                    onTap: () => _openAuthorProfile(
                                      story.sourceUser!.id,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.65),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.22),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.repeat_rounded,
                                            size: 13,
                                            color: StitchColors.secondary,
                                          ),
                                          const Gap(5),
                                          Text(
                                            'Dari @${story.sourceUser!.username}',
                                            style: const TextStyle(
                                              color: StitchColors.secondary,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            if (story.mentionedUsers.isNotEmpty)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: story.mentionedUsers.map((m) {
                                      return GestureDetector(
                                        onTap: () => _openAuthorProfile(m.id),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.65),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: StitchColors.secondary
                                                  .withValues(alpha: 0.75),
                                            ),
                                          ),
                                          child: Text(
                                            '@${m.username}',
                                            style: const TextStyle(
                                              color: StitchColors.secondary,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Caption Overlay
                      if (story.caption.isNotEmpty)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: widget.isArchivePreview
                              ? (isOwner && !isDesktop ? 164 : 112)
                              : (isOwner && !isDesktop
                                  ? 86
                                  : (story.canReshare ? 76 : 24)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.58),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: MentionText(
                              text: story.caption,
                              textAlign: TextAlign.center,
                              onMentionTap: _openUsernameProfile,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ),

                      // Reshare Button for Mentioned User
                      if (!isOwner && story.canReshare && !widget.isArchivePreview)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 18,
                          child: ElevatedButton.icon(
                            onPressed: _handleReshareCurrentStory,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: StitchColors.secondaryContainer,
                              foregroundColor:
                                  StitchColors.onSecondaryContainer,
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.repeat_rounded, size: 18),
                            label: const Text(
                              'Tambahkan ke story Anda',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),

                      // Story Viewers Bar on Mobile (<600px) - Owner Only
                      if (isOwner && !isDesktop)
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: widget.isArchivePreview ? 114 : 14,
                          child: GestureDetector(
                            onTap: () =>
                                _openStoryViewersPanel(asDialog: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.68),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Row(
                                children: [
                                  _buildStackedViewerAvatars(
                                    story.recentViewers,
                                  ),
                                  const Gap(10),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          story.viewCount > 0
                                              ? 'Dilihat oleh ${story.viewCount}'
                                              : 'Belum ada yang melihat',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          'Geser ke atas untuk melihat aktivitas',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.72),
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.keyboard_arrow_up_rounded,
                                    size: 18,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Archive Preview Action Bar (Restore / Expired / Delete)
                      if (widget.isArchivePreview && isOwner)
                        Positioned(
                          left: 14,
                          right: 14,
                          bottom: 16,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    !story.isExpired
                                        ? story.remainingTimeLabel
                                        : (story.isAutoArchived
                                            ? 'Diarsipkan otomatis setelah 24 jam'
                                            : 'Story sudah lewat 24 jam'),
                                    style: TextStyle(
                                      color: !story.isExpired
                                          ? StitchColors.secondaryContainer
                                          : StitchColors.onSurfaceVariant,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: story.isExpired
                                          ? OutlinedButton.icon(
                                              onPressed: null,
                                              style: OutlinedButton.styleFrom(
                                                disabledForegroundColor:
                                                    StitchColors
                                                        .onSurfaceVariant,
                                                side: BorderSide(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.2),
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.schedule_outlined,
                                                size: 16,
                                              ),
                                              label: const Text(
                                                'Sudah lewat 24 jam',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            )
                                          : ElevatedButton.icon(
                                              onPressed: _isActionBusy
                                                  ? null
                                                  : _handleRestoreFromArchive,
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: StitchColors
                                                    .secondaryContainer,
                                                foregroundColor: StitchColors
                                                    .onSecondaryContainer,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              icon: const Icon(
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
                                            ),
                                    ),
                                    const Gap(8),
                                    OutlinedButton.icon(
                                      onPressed: _isActionBusy
                                          ? null
                                          : _handleDeleteStory,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: StitchColors.error,
                                        side: BorderSide(
                                          color: StitchColors.error
                                              .withValues(alpha: 0.5),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Hapus',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                      if (_isActionBusy)
                        Container(
                          color: Colors.black.withValues(alpha: 0.45),
                          alignment: Alignment.center,
                          child: const CircularProgressIndicator(
                            color: StitchColors.secondaryContainer,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
                    if (isOwner && isDesktop)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 8),
                        child: InkWell(
                          onTap: () => _openStoryViewersPanel(asDialog: true),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: StitchColors.surfaceContainer
                                  .withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildStackedViewerAvatars(story.recentViewers),
                                const Gap(10),
                                Text(
                                  story.viewCount > 0
                                      ? 'Dilihat oleh ${story.viewCount}'
                                      : 'Belum ada yang melihat',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Gap(6),
                                Icon(
                                  Icons.open_in_new_rounded,
                                  size: 15,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
