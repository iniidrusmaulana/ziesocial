import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/model/memory_model.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/memory_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/story_video_player.dart';

class MemoryViewerView extends StatefulWidget {
  final List<MemoryItemModel> items;
  final int initialIndex;

  const MemoryViewerView({
    super.key,
    required this.items,
    this.initialIndex = 0,
  });

  @override
  State<MemoryViewerView> createState() => _MemoryViewerViewState();
}

class _MemoryViewerViewState extends State<MemoryViewerView> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.items.isEmpty ? 0 : widget.items.length - 1,
    );
  }

  Future<void> _openShareOptions(MemoryItemModel item) async {
    final user = context.read<LoginViewModel>().user;
    final userId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (userId <= 0) return;

    final target = await showModalBottomSheet<String>(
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
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Bagikan Kenangan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.onSurface,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.auto_stories_outlined,
                    color: StitchColors.secondaryContainer,
                  ),
                  title: const Text(
                    'Bagikan ke Story',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  subtitle: const Text(
                    'Buat story baru aktif 24 jam dari sekarang',
                    style: TextStyle(
                      color: StitchColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, 'story'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.dynamic_feed_rounded,
                    color: StitchColors.primary,
                  ),
                  title: const Text(
                    'Bagikan ke Feed',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  subtitle: const Text(
                    'Buat postingan baru di feed dengan media dan caption ini',
                    style: TextStyle(
                      color: StitchColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, 'feed'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (target == null || !mounted) return;

    final memVM = context.read<MemoryViewModel>();
    final storyVM = context.read<StoryViewModel>();
    final postVM = context.read<PostViewModel>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await memVM.shareMemory(
      userId: userId,
      item: item,
      target: target,
    );

    if (!mounted) return;
    if (ok) {
      if (target == 'story') {
        await storyVM.fetchActiveStories(currentUserId: userId);
      } else {
        await postVM.fetchPosts(currentUserId: userId);
      }
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            target == 'story'
                ? 'Kenangan berhasil dibagikan ke Story!'
                : 'Kenangan berhasil dibagikan ke Feed!',
            style: const TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            memVM.errorMessage ?? 'Gagal membagikan kenangan.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black);
    }

    final item = widget.items[_currentIndex];
    final isSharing = context.watch<MemoryViewModel>().isSharing;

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
                        ? StoryVideoPlayer(videoUrl: item.fullMediaUrl)
                        : (item.fullMediaUrl.isNotEmpty
                            ? Image.network(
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
                              )
                            : const Center(
                                child: Icon(
                                  Icons.history_edu_outlined,
                                  size: 56,
                                  color: StitchColors.secondaryContainer,
                                ),
                              )),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.7),
                            Colors.transparent,
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.78),
                          ],
                          stops: const [0.0, 0.25, 0.65, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapUp: (details) {
                            if (widget.items.length <= 1) return;
                            if (details.localPosition.dx <
                                constraints.maxWidth * 0.35) {
                              if (_currentIndex > 0) {
                                setState(() => _currentIndex--);
                              }
                            } else {
                              if (_currentIndex + 1 < widget.items.length) {
                                setState(() => _currentIndex++);
                              } else {
                                Navigator.pop(context);
                              }
                            }
                          },
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 14,
                    right: 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.items.length > 1) ...[
                          Row(
                            children: List.generate(widget.items.length, (i) {
                              return Expanded(
                                child: Container(
                                  height: 3,
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: i <= _currentIndex
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.3),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const Gap(12),
                        ],
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: StitchColors.storyRingGradient,
                              ),
                              child: const Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                            const Gap(10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Pada Hari Ini',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    'Hari ini ${item.yearsAgo} tahun lalu • ${item.originalDate.split(' ').first}',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 20,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (item.caption.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              item.caption,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const Gap(12),
                        ],
                        ElevatedButton.icon(
                          onPressed:
                              isSharing ? null : () => _openShareOptions(item),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: StitchColors.secondaryContainer,
                            foregroundColor: StitchColors.onSecondaryContainer,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: isSharing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: StitchColors.onSecondaryContainer,
                                  ),
                                )
                              : const Icon(Icons.share_rounded, size: 18),
                          label: const Text(
                            'Bagikan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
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
