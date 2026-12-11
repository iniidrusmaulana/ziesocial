import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/model/highlight_model.dart';
import 'package:ziesocial/viewmodel/highlight_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/widget/highlight_editor_sheet.dart';
import 'package:ziesocial/widget/mention_text.dart';
import 'package:ziesocial/widget/story_video_player.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class HighlightViewerView extends StatefulWidget {
  final int highlightId;
  final HighlightModel? initialHighlight;

  const HighlightViewerView({
    super.key,
    required this.highlightId,
    this.initialHighlight,
  });

  @override
  State<HighlightViewerView> createState() => _HighlightViewerViewState();
}

class _HighlightViewerViewState extends State<HighlightViewerView>
    with SingleTickerProviderStateMixin {
  static const Duration _imageDuration = Duration(seconds: 5);
  static const Duration _defaultVideoDuration = Duration(seconds: 15);

  late AnimationController _progressController;
  HighlightModel? _highlight;
  int _index = 0;
  bool _loading = true;
  bool _isPaused = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _highlight = widget.initialHighlight;
    _progressController = AnimationController(
      vsync: this,
      duration: _imageDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _next();
        }
      });
    _loadDetail();
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    final detail = await context
        .read<HighlightViewModel>()
        .fetchHighlightDetail(widget.highlightId);
    if (!mounted) return;
    if (detail == null || detail.items.isEmpty) {
      Navigator.pop(context, _changed);
      return;
    }
    setState(() {
      _highlight = detail;
      _index = _index.clamp(0, detail.items.length - 1);
      _loading = false;
    });
    _startCurrent();
  }

  void _startCurrent() {
    if (!mounted || _highlight == null || _highlight!.items.isEmpty) return;
    final item = _highlight!.items[_index];
    _progressController.stop();
    _progressController.duration =
        item.isVideo ? _defaultVideoDuration : _imageDuration;
    _progressController.value = 0;
    if (!_isPaused) _progressController.forward();
  }

  void _pause() {
    if (_isPaused) return;
    setState(() => _isPaused = true);
    _progressController.stop();
  }

  void _resume() {
    if (!_isPaused) return;
    setState(() => _isPaused = false);
    if (_progressController.value < 1.0) {
      _progressController.forward();
    }
  }

  void _next() {
    if (_highlight == null) return;
    if (_index + 1 < _highlight!.items.length) {
      setState(() => _index++);
      _startCurrent();
    } else {
      Navigator.pop(context, _changed);
    }
  }

  void _prev() {
    if (_highlight == null) return;
    if (_index > 0) {
      setState(() => _index--);
      _startCurrent();
    } else {
      _startCurrent();
    }
  }

  String _formatOriginalDate(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw.split(' ').first;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${dt.day} ${months[(dt.month - 1).clamp(0, 11)]} ${dt.year}';
  }

  Future<void> _openOwnerMenu(int currentUserId) async {
    final hl = _highlight;
    if (hl == null || hl.items.isEmpty) return;
    final currentItem = hl.items[_index];

    _pause();
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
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
                  Icons.edit_outlined,
                  color: StitchColors.secondaryContainer,
                ),
                title: const Text(
                  'Edit Sorotan (Nama / Cover)',
                  style: TextStyle(color: StitchColors.onSurface),
                ),
                onTap: () => Navigator.pop(ctx, 'edit'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.add_photo_alternate_outlined,
                  color: StitchColors.primary,
                ),
                title: const Text(
                  'Tambah Story ke Sorotan',
                  style: TextStyle(color: StitchColors.onSurface),
                ),
                onTap: () => Navigator.pop(ctx, 'add'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.remove_circle_outline,
                  color: StitchColors.error,
                ),
                title: const Text(
                  'Hapus Story Ini dari Sorotan',
                  style: TextStyle(color: StitchColors.error),
                ),
                onTap: () => Navigator.pop(ctx, 'remove_item'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: StitchColors.error,
                ),
                title: const Text(
                  'Hapus Sorotan',
                  style: TextStyle(
                    color: StitchColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, 'delete_highlight'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted) return;
    if (action == null) {
      _resume();
      return;
    }

    final vm = context.read<HighlightViewModel>();
    if (action == 'edit') {
      final ok = await HighlightEditorSheet.showEditMeta(
        context,
        userId: currentUserId,
        highlight: hl,
      );
      if (ok && mounted) {
        _changed = true;
        await _loadDetail();
        return;
      }
    } else if (action == 'add') {
      final ok = await HighlightEditorSheet.showAddMoreStories(
        context,
        userId: currentUserId,
        highlight: hl,
      );
      if (ok && mounted) {
        _changed = true;
        await _loadDetail();
        return;
      }
    } else if (action == 'remove_item') {
      final ok = await vm.removeItem(
        itemId: currentItem.id,
        userId: currentUserId,
      );
      if (ok && mounted) {
        _changed = true;
        await _loadDetail();
        return;
      }
    } else if (action == 'delete_highlight') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: StitchColors.surfaceContainerHigh,
          title: const Text(
            'Hapus Sorotan',
            style: TextStyle(color: StitchColors.onSurface),
          ),
          content: const Text(
            'Sorotan ini akan dihapus dari profil Anda. Story asli di arsip tetap aman.',
            style: TextStyle(color: StitchColors.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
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
        final ok = await vm.deleteHighlight(
          highlightId: hl.id,
          userId: currentUserId,
        );
        if (ok && mounted) {
          Navigator.pop(context, true);
          return;
        }
      }
    }

    if (mounted) _resume();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) ?? 0 : 0;
    final hl = _highlight;

    if (_loading || hl == null || hl.items.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(
            color: StitchColors.secondaryContainer,
          ),
        ),
      );
    }

    final item = hl.items[_index];
    final isOwner = currentUserId > 0 && currentUserId == hl.userId;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: StitchColors.surfaceContainerLowest,
                    child: item.isVideo
                        ? StoryVideoPlayer(
                            videoUrl: item.fullMediaUrl,
                            isPaused: _isPaused,
                            loop: false,
                            onDurationLoaded: (d) {
                              if (!mounted) return;
                              final ms = d.inMilliseconds.clamp(1000, 60000);
                              _progressController.duration =
                                  Duration(milliseconds: ms);
                              if (!_isPaused &&
                                  _progressController.value < 1.0) {
                                _progressController
                                    .forward(from: _progressController.value);
                              }
                            },
                            onEnded: () {
                              if (mounted && !_isPaused) _next();
                            },
                          )
                        : Image.network(
                            item.fullMediaUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.fallback,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                size: 48,
                                color: StitchColors.outline,
                              ),
                            ),
                          ),
                  ),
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
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) => GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapUp: (details) {
                          if (details.localPosition.dx <
                              constraints.maxWidth * 0.33) {
                            _prev();
                          } else {
                            _next();
                          }
                        },
                        onLongPressStart: (_) => _pause(),
                        onLongPressEnd: (_) => _resume(),
                        onLongPressCancel: _resume,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: _progressController,
                          builder: (_, _) => Row(
                            children: List.generate(hl.items.length, (i) {
                              final v = i < _index
                                  ? 1.0
                                  : (i == _index
                                      ? _progressController.value
                                      : 0.0);
                              return Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 2),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: v,
                                      minHeight: 3,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.3),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        const Gap(10),
                        Row(
                          children: [
                            UserAvatar(
                              radius: 17,
                              imageUrl: hl.fullCoverUrl.isNotEmpty
                                  ? hl.fullCoverUrl
                                  : hl.author?.fullAvatarUrl,
                              displayName: hl.title,
                              fontSize: 12,
                            ),
                            const Gap(10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hl.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    _formatOriginalDate(item.storyCreatedAt),
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isOwner)
                              IconButton(
                                icon: const Icon(
                                  Icons.more_vert_rounded,
                                  color: Colors.white,
                                ),
                                onPressed: () => _openOwnerMenu(currentUserId),
                              ),
                            IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(context, _changed),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (item.caption.isNotEmpty)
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
                        child: MentionText(
                          text: item.caption,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.4,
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
    );
  }
}
