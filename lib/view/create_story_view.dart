import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/mention_suggestion_box.dart';
import 'package:ziesocial/widget/story_video_player.dart';

class CreateStoryView extends StatefulWidget {
  const CreateStoryView({super.key});

  @override
  State<CreateStoryView> createState() => _CreateStoryViewState();
}

class _CreateStoryViewState extends State<CreateStoryView> {
  static const int _maxPhotoBytes = 10 * 1024 * 1024;
  static const int _maxVideoBytes = 50 * 1024 * 1024;
  static const int _maxVideoSeconds = 30;

  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedFile;
  Uint8List? _selectedBytes;
  bool _isVideo = false;
  Duration? _videoDuration;
  bool _isVideoTooLong = false;
  bool _allowReshare = true;
  final List<String> _mentionStickers = [];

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

  Future<void> _pickPhoto() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null) return;

    final fileSize = await image.length();
    if (fileSize > _maxPhotoBytes) {
      _showMessage('Ukuran foto story maksimal 10MB.', isError: true);
      return;
    }

    final fileName = image.name.isNotEmpty ? image.name : image.path;
    final extension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    if (extension.isNotEmpty &&
        extension != 'jpg' &&
        extension != 'jpeg' &&
        extension != 'png' &&
        extension != 'webp') {
      _showMessage('Format foto harus JPG, PNG, atau WEBP.', isError: true);
      return;
    }

    final bytes = await image.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedFile = image;
      _selectedBytes = bytes;
      _isVideo = false;
      _videoDuration = null;
      _isVideoTooLong = false;
    });
  }

  Future<void> _pickVideo() async {
    final video = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: _maxVideoSeconds),
    );
    if (video == null) return;

    final fileSize = await video.length();
    if (fileSize > _maxVideoBytes) {
      _showMessage('Ukuran video story maksimal 50MB.', isError: true);
      return;
    }

    final fileName = video.name.isNotEmpty ? video.name : video.path;
    final extension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : '';
    if (extension.isNotEmpty &&
        extension != 'mp4' &&
        extension != 'webm' &&
        extension != 'mov') {
      _showMessage('Format video harus MP4, WEBM, atau MOV.', isError: true);
      return;
    }

    final bytes = await video.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedFile = video;
      _selectedBytes = bytes;
      _isVideo = true;
      _videoDuration = null;
      _isVideoTooLong = false;
    });
  }

  Future<void> _shareStory() async {
    if (_selectedFile == null || _selectedBytes == null) {
      _showMessage('Silakan pilih foto atau video terlebih dahulu.');
      return;
    }

    if (_isVideo && _isVideoTooLong) {
      _showMessage(
        'Durasi video story maksimal $_maxVideoSeconds detik. Pilih video yang lebih pendek.',
        isError: true,
      );
      return;
    }

    final user = context.read<LoginViewModel>().user;
    if (user == null) {
      _showMessage('Silakan login terlebih dahulu.', isError: true);
      return;
    }

    final userId = int.tryParse(user.id) ?? 0;
    if (userId <= 0) return;

    String fileName = _selectedFile!.name;
    if (!fileName.contains('.')) {
      fileName = _isVideo ? 'story.mp4' : 'story.jpg';
    }

    final storyVM = context.read<StoryViewModel>();
    final success = await storyVM.createStory(
      userId: userId,
      filePath: _selectedFile!.path,
      fileBytes: _selectedBytes,
      fileName: fileName,
      caption: _captionController.text.trim(),
      allowReshare: _allowReshare,
      mentionedUsernames: _mentionStickers,
    );

    if (!mounted) return;

    if (success) {
      _showMessage('Story berhasil dibagikan!');
      Navigator.pop(context, true);
    } else {
      _showMessage(
        storyVM.errorMessage ?? 'Gagal membagikan story.',
        isError: true,
      );
    }
  }

  Future<void> _pickMentionSticker() async {
    final user = context.read<LoginViewModel>().user;
    final uid = user != null ? int.tryParse(user.id) : null;
    final picked = await MentionSuggestionBox.showUserPicker(
      context,
      currentUserId: uid,
      title: 'Sebut di Story',
    );
    if (picked == null || !mounted) return;
    if (!_mentionStickers.contains(picked.username)) {
      setState(() {
        _mentionStickers.add(picked.username);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUploading = context.watch<StoryViewModel>().isUploading;
    final currentUser = context.watch<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) : null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: StitchColors.onSurface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Tutup',
          onPressed: isUploading ? null : () => Navigator.pop(context),
        ),
        title: const Text(
          'Buat Story',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 460),
                      child: AspectRatio(
                        aspectRatio: 9 / 16,
                        child: Container(
                          decoration: BoxDecoration(
                            color: StitchColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: StitchColors.outlineVariant
                                  .withValues(alpha: 0.4),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(23),
                            child: _buildPreviewContent(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Gap(16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isUploading ? null : _pickPhoto,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: StitchColors.secondaryContainer,
                            side: BorderSide(
                              color: StitchColors.outlineVariant
                                  .withValues(alpha: 0.5),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.photo_outlined, size: 19),
                          label: const Text(
                            'Pilih Foto',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isUploading ? null : _pickVideo,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: StitchColors.primary,
                            side: BorderSide(
                              color: StitchColors.outlineVariant
                                  .withValues(alpha: 0.5),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.videocam_outlined, size: 19),
                          label: const Text(
                            'Pilih Video',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: isUploading ? null : _pickMentionSticker,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: StitchColors.secondary,
                          side: BorderSide(
                            color: StitchColors.secondary.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.alternate_email_rounded, size: 17),
                        label: const Text(
                          'Sebut',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: _mentionStickers.isEmpty
                            ? const Text(
                                'Tambahkan stiker @username di story',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: StitchColors.onSurfaceVariant,
                                ),
                              )
                            : Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _mentionStickers.map((uname) {
                                  return InputChip(
                                    label: Text(
                                      '@$uname',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: StitchColors.secondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    backgroundColor:
                                        StitchColors.surfaceContainerHigh,
                                    deleteIconColor:
                                        StitchColors.onSurfaceVariant,
                                    onDeleted: isUploading
                                        ? null
                                        : () => setState(
                                              () => _mentionStickers
                                                  .remove(uname),
                                            ),
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                  ),
                  const Gap(12),
                  MentionSuggestionBox(
                    controller: _captionController,
                    currentUserId: currentUserId,
                  ),
                  TextField(
                    controller: _captionController,
                    maxLength: 150,
                    maxLines: 2,
                    enabled: !isUploading,
                    style: const TextStyle(
                      color: StitchColors.onSurface,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Tulis caption story (opsional)...',
                      hintStyle: const TextStyle(
                        color: StitchColors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: StitchColors.surfaceContainer,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: StitchColors.outlineVariant
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: StitchColors.outlineVariant
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: StitchColors.secondaryContainer,
                        ),
                      ),
                    ),
                  ),
                  if (_isVideo && _isVideoTooLong) ...[
                    const Gap(12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: StitchColors.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: StitchColors.error,
                            size: 18,
                          ),
                          const Gap(8),
                          Expanded(
                            child: Text(
                              'Durasi video (${_videoDuration?.inSeconds ?? 0} detik) melebihi batas maksimal $_maxVideoSeconds detik.',
                              style: const TextStyle(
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
                  const Gap(8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: StitchColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: StitchColors.outlineVariant
                            .withValues(alpha: 0.25),
                      ),
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      activeThumbColor: StitchColors.secondaryContainer,
                      title: const Text(
                        'Izinkan dibagikan ulang oleh orang yang disebut',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: StitchColors.onSurface,
                        ),
                      ),
                      value: _allowReshare,
                      onChanged: isUploading
                          ? null
                          : (val) => setState(() => _allowReshare = val),
                    ),
                  ),
                  const Gap(14),
                  AppButton(
                    text: 'Bagikan ke Story',
                    icon: Icons.auto_awesome,
                    isLoading: isUploading,
                    onPressed: (_isVideo && _isVideoTooLong)
                        ? null
                        : _shareStory,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewContent() {
    if (_selectedBytes == null || _selectedFile == null) {
      return GestureDetector(
        onTap: _pickPhoto,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: StitchColors.surfaceContainerHigh,
                border: Border.all(
                  color:
                      StitchColors.secondaryContainer.withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.add_photo_alternate_outlined,
                size: 30,
                color: StitchColors.secondaryContainer,
              ),
            ),
            const Gap(14),
            const Text(
              'Pratinjau Story 9:16',
              style: TextStyle(
                color: StitchColors.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const Gap(6),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Aktif selama 24 jam, lalu otomatis tersimpan di Arsip Story',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: StitchColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_isVideo)
          StoryVideoPlayer(
            videoUrl: _selectedFile!.path,
            muted: true,
            onDurationLoaded: (duration) {
              if (!mounted) return;
              final tooLong = duration.inMilliseconds >
                  (_maxVideoSeconds * 1000) + 500;
              setState(() {
                _videoDuration = duration;
                _isVideoTooLong = tooLong;
              });
              if (tooLong) {
                _showMessage(
                  'Durasi video (${duration.inSeconds} detik) melebihi batas maksimal $_maxVideoSeconds detik.',
                  isError: true,
                );
              }
            },
          )
        else
          Image.memory(
            _selectedBytes!,
            fit: BoxFit.cover,
          ),
        if (_isVideo)
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.videocam, size: 14, color: Colors.white),
                  Gap(4),
                  Text(
                    'VIDEO',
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
        if (_mentionStickers.isNotEmpty)
          Positioned(
            left: 14,
            right: 14,
            top: _isVideo ? 46 : 16,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: _mentionStickers.map((uname) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: StitchColors.secondary.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Text(
                    '@$uname',
                    style: const TextStyle(
                      color: StitchColors.secondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _captionController,
          builder: (_, value, _) {
            final text = value.text.trim();
            if (text.isEmpty) return const SizedBox.shrink();
            return Positioned(
              left: 14,
              right: 14,
              bottom: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
