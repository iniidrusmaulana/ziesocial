import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/story_video_player.dart';

class StoryReshareSheet {
  static Future<bool> show(
    BuildContext context, {
    required int storyId,
    required String sourceUsername,
    required String mediaUrl,
    required String mediaType,
    String initialCaption = '',
  }) async {
    final user = context.read<LoginViewModel>().user;
    final userId = user != null ? int.tryParse(user.id) ?? 0 : 0;
    if (userId <= 0) return false;

    final fullUrl = ApiConstants.getMediaUrl(mediaUrl, mediaType: mediaType);
    final isVideo = mediaType.toLowerCase() == 'video';
    final captionCtrl = TextEditingController(text: initialCaption);
    bool isSubmitting = false;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: StitchColors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const Text(
                      'Tambahkan ke Story Anda',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: StitchColors.onSurface,
                      ),
                    ),
                    const Gap(14),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: AspectRatio(
                          aspectRatio: 9 / 16,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: StitchColors.surfaceContainerLowest,
                                  child: isVideo
                                      ? StoryVideoPlayer(
                                          videoUrl: fullUrl,
                                          muted: true,
                                        )
                                      : Image.network(
                                          fullUrl,
                                          fit: BoxFit.cover,
                                          webHtmlElementStrategy:
                                              WebHtmlElementStrategy.fallback,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.broken_image_outlined,
                                            color: StitchColors.outline,
                                          ),
                                        ),
                                ),
                                Positioned(
                                  top: 10,
                                  left: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Dari @$sourceUsername',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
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
                    const Gap(14),
                    TextField(
                      controller: captionCtrl,
                      maxLength: 150,
                      maxLines: 2,
                      enabled: !isSubmitting,
                      style: const TextStyle(
                        color: StitchColors.onSurface,
                        fontSize: 13.5,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Tambahkan caption (opsional)...',
                        hintStyle: const TextStyle(
                          color: StitchColors.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                        filled: true,
                        fillColor: StitchColors.surfaceContainerLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const Gap(10),
                    ElevatedButton.icon(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              setSheetState(() => isSubmitting = true);
                              final storyVM = context.read<StoryViewModel>();
                              final ok = await storyVM.reshareStory(
                                storyId: storyId,
                                userId: userId,
                                caption: captionCtrl.text.trim(),
                              );
                              if (!sheetCtx.mounted) return;
                              if (ok) {
                                Navigator.pop(sheetCtx, true);
                              } else {
                                setSheetState(() => isSubmitting = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor:
                                        StitchColors.errorContainer,
                                    content: Text(
                                      storyVM.errorMessage ??
                                          'Gagal membagikan ulang story.',
                                      style: const TextStyle(
                                        color: StitchColors.error,
                                      ),
                                    ),
                                  ),
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StitchColors.secondaryContainer,
                        foregroundColor: StitchColors.onSecondaryContainer,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: isSubmitting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: StitchColors.onSecondaryContainer,
                              ),
                            )
                          : const Icon(Icons.auto_awesome, size: 18),
                      label: const Text(
                        'Bagikan ke Story',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    captionCtrl.dispose();
    return result == true;
  }
}
