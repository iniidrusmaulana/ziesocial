import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/viewmodel/create_post_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/app_text_field.dart';
import 'package:ziesocial/widget/feed_video_player.dart';
import 'package:ziesocial/widget/mention_suggestion_box.dart';

class _EditableSlide {
  final String keyId;
  final PostMediaModel? existing;
  final DraftSlideItem? draft;

  _EditableSlide({
    required this.keyId,
    this.existing,
    this.draft,
  });

  bool get isVideo =>
      draft != null ? draft!.isVideo : (existing?.isVideo ?? false);
  bool get isTooLong => draft?.isTooLong ?? false;
}

class EditPostView extends StatefulWidget {
  final PostModel post;

  const EditPostView({super.key, required this.post});

  @override
  State<EditPostView> createState() => _EditPostViewState();
}

class _EditPostViewState extends State<EditPostView> {
  late final TextEditingController _captionController;
  final ImagePicker _picker = ImagePicker();

  final List<_EditableSlide> _slides = [];
  int _selectedPreviewIndex = 0;
  int _seed = 0;
  bool _isLoading = false;
  String? _statusText;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController(text: widget.post.caption);
    for (final m in widget.post.media) {
      _slides.add(
        _EditableSlide(
          keyId: 'exist_${m.id}_${++_seed}',
          existing: m,
        ),
      );
    }
  }

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = false}) {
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

  Future<void> _addPhotos() async {
    if (_slides.length >= ApiConstants.maxPostSlides) {
      _showMessage(
        'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.',
        isError: true,
      );
      return;
    }

    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;

    for (final img in picked) {
      if (_slides.length >= ApiConstants.maxPostSlides) {
        _showMessage(
          'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.',
          isError: true,
        );
        break;
      }

      final size = await img.length();
      if (size > ApiConstants.maxPostImageBytes) {
        _showMessage('Ukuran foto maksimal 10MB.', isError: true);
        continue;
      }

      final bytes = await img.readAsBytes();
      final rawName = img.name.isNotEmpty ? img.name : img.path;
      final fileName = rawName.contains('.') ? rawName : 'slide_${++_seed}.jpg';
      if (!mounted) return;
      setState(() {
        final draft = DraftSlideItem(
          localId: 'new_${++_seed}',
          file: img,
          bytes: bytes,
          fileName: fileName,
          isVideo: false,
        );
        _slides.add(_EditableSlide(keyId: draft.localId, draft: draft));
        _selectedPreviewIndex = _slides.length - 1;
      });
    }
  }

  Future<void> _addVideo() async {
    if (_slides.length >= ApiConstants.maxPostSlides) {
      _showMessage(
        'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.',
        isError: true,
      );
      return;
    }

    final video = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: ApiConstants.maxPostVideoSeconds),
    );
    if (video == null) return;

    final size = await video.length();
    if (size > ApiConstants.maxPostVideoBytes) {
      _showMessage('Ukuran video maksimal 100MB.', isError: true);
      return;
    }

    final rawName = video.name.isNotEmpty ? video.name : video.path;
    final ext = rawName.contains('.')
        ? rawName.split('.').last.toLowerCase()
        : '';
    if (ext.isNotEmpty && ext != 'mp4' && ext != 'webm') {
      _showMessage('Format video harus MP4 atau WEBM.', isError: true);
      return;
    }

    final bytes = await video.readAsBytes();
    final fileName = rawName.contains('.') ? rawName : 'video_${++_seed}.mp4';
    if (!mounted) return;
    setState(() {
      final draft = DraftSlideItem(
        localId: 'new_${++_seed}',
        file: video,
        bytes: bytes,
        fileName: fileName,
        isVideo: true,
      );
      _slides.add(_EditableSlide(keyId: draft.localId, draft: draft));
      _selectedPreviewIndex = _slides.length - 1;
    });
  }

  void _removeSlide(int index) {
    if (_slides.length <= 1) {
      _showMessage('Postingan harus memiliki minimal 1 slide.', isError: true);
      return;
    }
    setState(() {
      _slides.removeAt(index);
      if (_selectedPreviewIndex >= _slides.length) {
        _selectedPreviewIndex = _slides.length - 1;
      }
    });
  }

  void _reorderSlide(int oldIndex, int newIndex) {
    setState(() {
      final moved = _slides.removeAt(oldIndex);
      _slides.insert(newIndex, moved);
      _selectedPreviewIndex = newIndex;
    });
  }

  Future<void> _saveChanges() async {
    final user = context.read<LoginViewModel>().user;
    if (user == null) return;

    if (_slides.isEmpty) {
      _showMessage('Postingan harus memiliki minimal 1 slide.', isError: true);
      return;
    }

    if (_slides.any((s) => s.isTooLong)) {
      _showMessage(
        'Ada video melebihi durasi maksimal ${ApiConstants.maxPostVideoSeconds} detik.',
        isError: true,
      );
      return;
    }

    final userId = int.tryParse(user.id) ?? 0;
    final caption = _captionController.text.trim();

    setState(() {
      _isLoading = true;
      _statusText = 'Menyimpan perubahan...';
    });

    final postVM = context.read<PostViewModel>();
    final orderedExistingOrNull = <int?>[];
    final newSlidesByFinalIndex = <int, DraftSlideItem>{};
    for (int i = 0; i < _slides.length; i++) {
      final s = _slides[i];
      if (s.existing != null && s.existing!.id > 0) {
        orderedExistingOrNull.add(s.existing!.id);
      } else if (s.draft != null) {
        orderedExistingOrNull.add(null);
        newSlidesByFinalIndex[i] = s.draft!;
      }
    }

    final bool success;
    if (orderedExistingOrNull.isNotEmpty) {
      success = await postVM.updatePostSlides(
        userId: userId,
        postId: widget.post.id,
        caption: caption,
        orderedExistingOrNullIds: orderedExistingOrNull,
        newSlidesByFinalIndex: newSlidesByFinalIndex,
        onProgress: (msg) {
          if (mounted) setState(() => _statusText = msg);
        },
      );
    } else {
      success = await postVM.updatePost(
        userId: userId,
        postId: widget.post.id,
        caption: caption,
      );
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _statusText = null;
    });

    if (success) {
      _showMessage('Postingan berhasil diperbarui.');
      Navigator.pop(context, true);
    } else {
      _showMessage(
        postVM.errorMessage ?? 'Gagal memperbarui postingan.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSlide = _slides.isNotEmpty
        ? _slides[_selectedPreviewIndex.clamp(0, _slides.length - 1)]
        : null;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        title: const Text(
          'Edit Postingan',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: StitchColors.secondaryContainer.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_slides.length}/${ApiConstants.maxPostSlides}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StitchColors.secondaryContainer,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              ShellLayoutMetrics.contentBottomPadding(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (activeSlide != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      height: 280,
                      width: double.infinity,
                      color: StitchColors.surfaceContainerLowest,
                      child: activeSlide.draft != null
                          ? (activeSlide.isVideo
                              ? FeedVideoPlayer(
                                  key: ValueKey<String>(activeSlide.keyId),
                                  playerId: 'edit_${activeSlide.keyId}',
                                  videoUrl: activeSlide.draft!.file.path,
                                  isActiveSlide: true,
                                  autoPlayOnVisible: false,
                                  onDurationLoaded: (dur) {
                                    if (!mounted) return;
                                    final tooLong = dur.inMilliseconds >
                                        (ApiConstants.maxPostVideoSeconds *
                                                1000) +
                                            500;
                                    setState(() {
                                      activeSlide.draft!.duration = dur;
                                      activeSlide.draft!.isTooLong = tooLong;
                                    });
                                    if (tooLong) {
                                      _showMessage(
                                        'Durasi video melebihi batas maksimal 60 detik.',
                                        isError: true,
                                      );
                                    }
                                  },
                                )
                              : Image.memory(
                                  activeSlide.draft!.bytes,
                                  fit: BoxFit.cover,
                                ))
                          : (activeSlide.isVideo
                              ? FeedVideoPlayer(
                                  key: ValueKey<String>(activeSlide.keyId),
                                  playerId: 'edit_exist_${activeSlide.keyId}',
                                  videoUrl: activeSlide.existing!.fullUrl,
                                  isActiveSlide: true,
                                  autoPlayOnVisible: false,
                                )
                              : Image.network(
                                  activeSlide.existing!.fullUrl,
                                  fit: BoxFit.cover,
                                  webHtmlElementStrategy:
                                      WebHtmlElementStrategy.fallback,
                                )),
                    ),
                  ),
                const Gap(12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLoading ? null : _addPhotos,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: StitchColors.secondaryContainer,
                          side: const BorderSide(
                            color: StitchColors.outlineVariant,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Tambah Foto'),
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLoading ? null : _addVideo,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: StitchColors.primary,
                          side: const BorderSide(
                            color: StitchColors.outlineVariant,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.videocam_outlined, size: 18),
                        label: const Text('Tambah Video'),
                      ),
                    ),
                  ],
                ),
                if (_slides.isNotEmpty) ...[
                  const Gap(12),
                  const Text(
                    'Slide Postingan (seret untuk ubah urutan, minimal 1 slide)',
                    style: TextStyle(
                      fontSize: 12,
                      color: StitchColors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Gap(8),
                  SizedBox(
                    height: 80,
                    child: ReorderableListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _slides.length,
                      onReorderItem: _isLoading ? (_, _) {} : _reorderSlide,
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        final selected = index == _selectedPreviewIndex;
                        return Container(
                          key: ValueKey<String>(slide.keyId),
                          width: 72,
                          margin: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedPreviewIndex = index),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: StitchColors.surfaceContainerLowest,
                                      border: Border.all(
                                        color: selected
                                            ? StitchColors.secondaryContainer
                                            : StitchColors.outlineVariant
                                                .withValues(alpha: 0.4),
                                        width: selected ? 2 : 1,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: slide.isVideo
                                        ? const Center(
                                            child: Icon(
                                              Icons.play_circle_fill_rounded,
                                              color: StitchColors.primary,
                                              size: 28,
                                            ),
                                          )
                                        : (slide.draft != null
                                            ? Image.memory(
                                                slide.draft!.bytes,
                                                fit: BoxFit.cover,
                                              )
                                            : Image.network(
                                                slide.existing!.fullUrl,
                                                fit: BoxFit.cover,
                                                webHtmlElementStrategy:
                                                    WebHtmlElementStrategy
                                                        .fallback,
                                              )),
                                  ),
                                ),
                                if (!_isLoading && _slides.length > 1)
                                  Positioned(
                                    top: 3,
                                    right: 3,
                                    child: GestureDetector(
                                      onTap: () => _removeSlide(index),
                                      child: Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.75),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const Gap(18),
                Builder(
                  builder: (ctx) {
                    final u = ctx.watch<LoginViewModel>().user;
                    final uid = u != null ? int.tryParse(u.id) : null;
                    return MentionSuggestionBox(
                      controller: _captionController,
                      currentUserId: uid,
                    );
                  },
                ),
                AppTextField(
                  controller: _captionController,
                  labelText: 'Caption',
                  hintText: 'Tulis caption...',
                  maxLines: 4,
                  maxLength: 500,
                  prefixIcon: const Icon(Icons.edit_note_outlined),
                ),
                if (_statusText != null) ...[
                  const Gap(12),
                  Text(
                    _statusText!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StitchColors.secondaryContainer,
                    ),
                  ),
                ],
                const Gap(20),
                AppButton(
                  text: 'Simpan Perubahan',
                  icon: Icons.check_circle_outline,
                  isLoading: _isLoading,
                  onPressed: _saveChanges,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
