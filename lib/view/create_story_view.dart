import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/story_video_player.dart';

class CreateStoryView extends StatefulWidget {
  const CreateStoryView({super.key});

  @override
  State<CreateStoryView> createState() => _CreateStoryViewState();
}

class _CreateStoryViewState extends State<CreateStoryView> {
  final TextEditingController _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedFile;
  Uint8List? _selectedBytes;
  bool _isVideo = false;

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
    if (fileSize > 15 * 1024 * 1024) {
      _showMessage('Ukuran foto story maksimal 15MB.', isError: true);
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
    });
  }

  Future<void> _pickVideo() async {
    final video = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(seconds: 60),
    );
    if (video == null) return;

    final fileSize = await video.length();
    if (fileSize > 30 * 1024 * 1024) {
      _showMessage('Ukuran video story maksimal 30MB.', isError: true);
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
    });
  }

  Future<void> _shareStory() async {
    if (_selectedFile == null || _selectedBytes == null) {
      _showMessage('Silakan pilih foto atau video terlebih dahulu.');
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

  @override
  Widget build(BuildContext context) {
    final isUploading = context.watch<StoryViewModel>().isUploading;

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
                  const Gap(14),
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
                  const Gap(14),
                  AppButton(
                    text: 'Bagikan ke Story',
                    icon: Icons.auto_awesome,
                    isLoading: isUploading,
                    onPressed: _shareStory,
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
