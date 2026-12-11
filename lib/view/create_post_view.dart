import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/viewmodel/create_post_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/app_text_field.dart';
import 'package:ziesocial/widget/feed_video_player.dart';
import 'package:ziesocial/widget/mention_suggestion_box.dart';

class CreatePostView extends StatefulWidget {
  const CreatePostView({super.key});

  @override
  State<CreatePostView> createState() => _CreatePostViewState();
}

class _CreatePostViewState extends State<CreatePostView> {
  final _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  final List<DraftSlideItem> _slides = [];
  int _selectedPreviewIndex = 0;
  int _idSeed = 0;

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

  Future<void> _pickPhotos() async {
    final remaining = ApiConstants.maxPostSlides - _slides.length;
    if (remaining <= 0) {
      _showMessage(
        'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.',
        isError: true,
      );
      return;
    }

    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;

    int added = 0;
    bool hitLimit = false;
    for (final img in picked) {
      if (_slides.length >= ApiConstants.maxPostSlides) {
        hitLimit = true;
        break;
      }

      final fileSize = await img.length();
      if (fileSize > ApiConstants.maxPostImageBytes) {
        _showMessage(
          'Foto "${img.name}" melebihi batas maksimal 10MB.',
          isError: true,
        );
        continue;
      }

      final rawName = img.name.isNotEmpty ? img.name : img.path;
      final ext = rawName.contains('.')
          ? rawName.split('.').last.toLowerCase()
          : '';
      if (ext.isNotEmpty &&
          ext != 'jpg' &&
          ext != 'jpeg' &&
          ext != 'png' &&
          ext != 'webp') {
        _showMessage(
          'Format foto harus JPG, PNG, atau WEBP.',
          isError: true,
        );
        continue;
      }

      final bytes = await img.readAsBytes();
      final fileName = rawName.contains('.') ? rawName : 'post_${++_idSeed}.jpg';
      if (!mounted) return;
      setState(() {
        _slides.add(
          DraftSlideItem(
            localId: 'slide_${++_idSeed}',
            file: img,
            bytes: bytes,
            fileName: fileName,
            isVideo: false,
          ),
        );
        _selectedPreviewIndex = _slides.length - 1;
      });
      added++;
    }

    if (hitLimit) {
      _showMessage(
        'Maksimal ${ApiConstants.maxPostSlides} slide per postingan. Sebagian file tidak ditambahkan.',
        isError: true,
      );
    } else if (added == 0 && picked.isNotEmpty) {
      _showMessage('Tidak ada foto valid yang ditambahkan.', isError: true);
    }
  }

  Future<void> _pickVideo() async {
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

    final fileSize = await video.length();
    if (fileSize > ApiConstants.maxPostVideoBytes) {
      _showMessage(
        'Ukuran video postingan maksimal 100MB.',
        isError: true,
      );
      return;
    }

    final rawName = video.name.isNotEmpty ? video.name : video.path;
    final ext = rawName.contains('.')
        ? rawName.split('.').last.toLowerCase()
        : '';
    if (ext.isNotEmpty && ext != 'mp4' && ext != 'webm') {
      _showMessage(
        'Format video harus MP4 atau WEBM.',
        isError: true,
      );
      return;
    }

    final bytes = await video.readAsBytes();
    final fileName = rawName.contains('.') ? rawName : 'video_${++_idSeed}.mp4';
    if (!mounted) return;
    setState(() {
      _slides.add(
        DraftSlideItem(
          localId: 'slide_${++_idSeed}',
          file: video,
          bytes: bytes,
          fileName: fileName,
          isVideo: true,
        ),
      );
      _selectedPreviewIndex = _slides.length - 1;
    });
  }

  void _removeSlide(int index) {
    if (index < 0 || index >= _slides.length) return;
    setState(() {
      _slides.removeAt(index);
      if (_slides.isEmpty) {
        _selectedPreviewIndex = 0;
      } else if (_selectedPreviewIndex >= _slides.length) {
        _selectedPreviewIndex = _slides.length - 1;
      }
    });
  }

  void _reorderSlide(int oldIndex, int newIndex) {
    setState(() {
      final item = _slides.removeAt(oldIndex);
      _slides.insert(newIndex, item);
      _selectedPreviewIndex = newIndex;
    });
  }

  Future<void> _createPost() async {
    if (_slides.isEmpty) {
      _showMessage('Silakan pilih minimal 1 foto atau video terlebih dahulu.');
      return;
    }

    if (_slides.length > ApiConstants.maxPostSlides) {
      _showMessage(
        'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.',
        isError: true,
      );
      return;
    }

    final tooLongSlide = _slides.where((s) => s.isVideo && s.isTooLong).toList();
    if (tooLongSlide.isNotEmpty) {
      _showMessage(
        'Ada video dengan durasi melebihi batas maksimal ${ApiConstants.maxPostVideoSeconds} detik. Hapus video tersebut terlebih dahulu.',
        isError: true,
      );
      return;
    }

    final user = context.read<LoginViewModel>().user;
    if (user == null) {
      _showMessage('User belum login.', isError: true);
      return;
    }

    final parsedUserId = int.tryParse(user.id.toString()) ?? 0;
    final createVM = context.read<CreatePostViewModel>();

    final success = await createVM.createMultiSlidePost(
      userId: parsedUserId,
      slides: List<DraftSlideItem>.from(_slides),
      caption: _captionController.text.trim(),
    );

    if (!mounted) return;

    if (success) {
      _showMessage(createVM.successMessage ?? 'Postingan berhasil dibuat.');
      Navigator.pop(context, true);
    } else {
      _showMessage(
        createVM.errorMessage ?? 'Gagal membuat postingan.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final createVM = context.watch<CreatePostViewModel>();
    final isLoading = createVM.isLoading;
    final hasTooLongVideo = _slides.any((s) => s.isVideo && s.isTooLong);
    final activeSlide = _slides.isNotEmpty
        ? _slides[_selectedPreviewIndex.clamp(0, _slides.length - 1)]
        : null;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        title: const Text(
          'Buat Postingan Baru',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          if (_slides.isNotEmpty)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 16),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: StitchColors.secondaryContainer.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: StitchColors.secondaryContainer.withValues(alpha: 0.5),
                  ),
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
                // Active Slide Preview
                Container(
                  height: 300,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: StitchColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: StitchColors.outlineVariant.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: activeSlide != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(21),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (activeSlide.isVideo)
                                FeedVideoPlayer(
                                  key: ValueKey<String>(activeSlide.localId),
                                  playerId: 'draft_${activeSlide.localId}',
                                  videoUrl: activeSlide.file.path,
                                  isActiveSlide: true,
                                  autoPlayOnVisible: false,
                                  onDurationLoaded: (dur) {
                                    if (!mounted) return;
                                    final tooLong = dur.inMilliseconds >
                                        (ApiConstants.maxPostVideoSeconds *
                                                1000) +
                                            500;
                                    if (activeSlide.duration != dur ||
                                        activeSlide.isTooLong != tooLong) {
                                      setState(() {
                                        activeSlide.duration = dur;
                                        activeSlide.isTooLong = tooLong;
                                      });
                                      if (tooLong) {
                                        _showMessage(
                                          'Durasi video (${dur.inSeconds} detik) melebihi batas maksimal ${ApiConstants.maxPostVideoSeconds} detik.',
                                          isError: true,
                                        );
                                      }
                                    }
                                  },
                                )
                              else
                                Image.memory(
                                  activeSlide.bytes,
                                  fit: BoxFit.cover,
                                ),
                              Positioned(
                                top: 12,
                                right: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Slide ${_selectedPreviewIndex + 1}/${_slides.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : GestureDetector(
                          onTap: isLoading ? null : _pickPhotos,
                          behavior: HitTestBehavior.opaque,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: StitchColors.surfaceContainerHigh,
                                  border: Border.all(
                                    color: StitchColors.secondaryContainer
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 28,
                                  color: StitchColors.secondaryContainer,
                                ),
                              ),
                              const Gap(12),
                              const Text(
                                'Pilih hingga 20 foto atau video',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: StitchColors.onSurface,
                                ),
                              ),
                              const Gap(4),
                              const Text(
                                'Foto JPG/PNG/WEBP (maks 10MB) • Video MP4/WEBM (maks 100MB, 60 detik)',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: StitchColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),

                const Gap(12),

                // Media picker action buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isLoading ? null : _pickPhotos,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: StitchColors.secondaryContainer,
                          side: BorderSide(
                            color: StitchColors.outlineVariant
                                .withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text(
                          'Tambah Foto',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isLoading ? null : _pickVideo,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: StitchColors.primary,
                          side: BorderSide(
                            color: StitchColors.outlineVariant
                                .withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.videocam_outlined, size: 18),
                        label: const Text(
                          'Tambah Video',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),

                // Reorderable Thumbnails Strip
                if (_slides.isNotEmpty) ...[
                  const Gap(14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Urutan Slide (seret untuk mengatur)',
                        style: TextStyle(
                          fontSize: 12,
                          color: StitchColors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${_slides.length}/${ApiConstants.maxPostSlides}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: StitchColors.secondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const Gap(8),
                  SizedBox(
                    height: 82,
                    child: ReorderableListView.builder(
                      scrollDirection: Axis.horizontal,
                      buildDefaultDragHandles: true,
                      itemCount: _slides.length,
                      onReorderItem: isLoading ? (_, _) {} : _reorderSlide,
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        final isSelected = index == _selectedPreviewIndex;
                        return Container(
                          key: ValueKey<String>(slide.localId),
                          width: 74,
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
                                        color: slide.isTooLong
                                            ? StitchColors.error
                                            : (isSelected
                                                ? StitchColors.secondaryContainer
                                                : StitchColors.outlineVariant
                                                    .withValues(alpha: 0.4)),
                                        width: isSelected ? 2 : 1,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: slide.isVideo
                                        ? const Center(
                                            child: Icon(
                                              Icons.play_circle_fill_rounded,
                                              color: StitchColors.primary,
                                              size: 30,
                                            ),
                                          )
                                        : Image.memory(
                                            slide.bytes,
                                            fit: BoxFit.cover,
                                          ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 4,
                                  left: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                if (!isLoading)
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

                if (hasTooLongVideo) ...[
                  const Gap(12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: StitchColors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: StitchColors.error,
                          size: 18,
                        ),
                        Gap(8),
                        Expanded(
                          child: Text(
                            'Video melebihi batas durasi maksimal 60 detik. Hapus video tersebut agar dapat mempublikasikan.',
                            style: TextStyle(
                              color: StitchColors.error,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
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

                // Caption Field
                AppTextField(
                  controller: _captionController,
                  labelText: 'Caption & Hashtag',
                  hintText: 'Tulis caption keren Anda... (#travel #tech)',
                  maxLines: 4,
                  maxLength: 500,
                  prefixIcon: const Icon(Icons.edit_note_outlined),
                ),

                if (isLoading && createVM.uploadStatusText != null) ...[
                  const Gap(14),
                  Text(
                    createVM.uploadStatusText!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: StitchColors.secondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Gap(6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: createVM.totalSlidesToUpload > 0
                          ? createVM.uploadProgress
                          : null,
                      minHeight: 6,
                      backgroundColor: StitchColors.surfaceContainerHigh,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        StitchColors.secondaryContainer,
                      ),
                    ),
                  ),
                ],

                const Gap(20),

                AppButton(
                  text: 'Publikasikan Postingan',
                  icon: Icons.send_rounded,
                  isLoading: isLoading,
                  onPressed: hasTooLongVideo ? null : _createPost,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
