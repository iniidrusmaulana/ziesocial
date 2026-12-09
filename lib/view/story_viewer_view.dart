import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/model/story_model.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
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
  static const Duration _storyDuration = Duration(seconds: 5);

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
      duration: _storyDuration,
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

  void _openStoryOptionsMenu() {
    _pause();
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
          if (_dragOffsetY > 90 || (details.primaryVelocity ?? 0) > 550) {
            Navigator.pop(context);
          } else {
            setState(() => _dragOffsetY = 0.0);
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dragOffsetY),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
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
                                        _formatRelativeTime(story.createdAt),
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.78),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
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
                          ],
                        ),
                      ),

                      // Caption Overlay
                      if (story.caption.isNotEmpty)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 24,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.58),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              story.caption,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                              ),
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
            ),
          ),
        ),
      ),
    );
  }
}
