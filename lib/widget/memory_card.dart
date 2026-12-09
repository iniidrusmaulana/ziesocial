import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/memory_model.dart';
import 'package:ziesocial/view/memory_viewer_view.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/memory_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';

class MemoryCard extends StatelessWidget {
  final List<MemoryItemModel> items;
  final VoidCallback? onDismiss;
  final VoidCallback? onShared;

  const MemoryCard({
    super.key,
    required this.items,
    this.onDismiss,
    this.onShared,
  });

  Future<void> _showSharePicker(
    BuildContext context,
    MemoryItemModel item,
  ) async {
    final user = context.read<LoginViewModel>().user;
    final userId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (userId <= 0) return;

    final target = await showModalBottomSheet<String>(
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

    if (target == null || !context.mounted) return;

    final memVM = context.read<MemoryViewModel>();
    final storyVM = context.read<StoryViewModel>();
    final postVM = context.read<PostViewModel>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await memVM.shareMemory(
      userId: userId,
      item: item,
      target: target,
    );

    if (!context.mounted) return;
    if (ok) {
      if (target == 'story') {
        await storyVM.fetchActiveStories(currentUserId: userId);
      } else {
        await postVM.fetchPosts(currentUserId: userId);
      }
      onShared?.call();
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

  void _openViewer(BuildContext context) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.storyViewer),
        builder: (_) => MemoryViewerView(items: items),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final featured = items.first;

    return GestureDetector(
      onTap: () => _openViewer(context),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              StitchColors.surfaceContainerHigh.withValues(alpha: 0.92),
              StitchColors.surfaceContainer.withValues(alpha: 0.92),
            ],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: StitchColors.secondaryContainer.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 64,
                height: 84,
                color: StitchColors.surfaceContainerLowest,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!featured.isVideo && featured.fullMediaUrl.isNotEmpty)
                      Image.network(
                        featured.fullMediaUrl,
                        fit: BoxFit.cover,
                        webHtmlElementStrategy:
                            WebHtmlElementStrategy.fallback,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.auto_awesome,
                          color: StitchColors.secondaryContainer,
                        ),
                      )
                    else
                      const Center(
                        child: Icon(
                          Icons.play_circle_outline_rounded,
                          size: 30,
                          color: StitchColors.secondaryContainer,
                        ),
                      ),
                    if (items.length > 1)
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '+${items.length - 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Gap(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 14,
                        color: StitchColors.secondaryContainer,
                      ),
                      const Gap(5),
                      const Expanded(
                        child: Text(
                          'Pada Hari Ini',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: StitchColors.onSurface,
                          ),
                        ),
                      ),
                      if (onDismiss != null)
                        InkWell(
                          onTap: onDismiss,
                          borderRadius: BorderRadius.circular(999),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Gap(3),
                  Text(
                    'Hari ini ${featured.yearsAgo} tahun lalu',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: StitchColors.secondary,
                    ),
                  ),
                  const Gap(8),
                  ElevatedButton.icon(
                    onPressed: () => _showSharePicker(context, featured),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: StitchColors.secondaryContainer,
                      foregroundColor: StitchColors.onSecondaryContainer,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 15),
                    label: const Text(
                      'Bagikan',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
