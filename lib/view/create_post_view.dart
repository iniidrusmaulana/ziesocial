import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/viewmodel/create_post_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/app_text_field.dart';

class CreatePostView extends StatefulWidget {
  const CreatePostView({super.key});

  @override
  State<CreatePostView> createState() => _CreatePostViewState();
}

class _CreatePostViewState extends State<CreatePostView> {
  final _captionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null) return;

    final fileSize = await image.length();
    if (fileSize > 5 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'Ukuran gambar maksimal 5MB.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'Format gambar harus JPG, PNG, atau WEBP.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    final bytes = await image.readAsBytes();
    setState(() {
      _selectedImage = image;
      _selectedImageBytes = bytes;
    });
  }

  Future<void> _createPost() async {
    if (_selectedImage == null || _selectedImageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Silakan pilih gambar terlebih dahulu.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      return;
    }

    final user = context.read<LoginViewModel>().user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'User belum login.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    final parsedUserId = int.tryParse(user.id.toString()) ?? 0;

    String fileName = _selectedImage!.name;
    if (!fileName.contains('.')) {
      fileName = 'post.jpg';
    }

    final response = await context.read<CreatePostViewModel>().createPost(
          userId: parsedUserId,
          imagePath: _selectedImage!.path,
          imageBytes: _selectedImageBytes,
          imageName: fileName,
          caption: _captionController.text.trim(),
        );

    if (!mounted) return;

    if (response) {
      final message = context.read<CreatePostViewModel>().successMessage ??
          'Post berhasil dibuat.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            message,
            style: const TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      Navigator.pop(context, true);
    } else {
      final message = context.read<CreatePostViewModel>().errorMessage ??
          'Gagal membuat post.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            message,
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<CreatePostViewModel>().isLoading;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        title: const Text(
          'Buat Postingan Baru',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              ShellLayoutMetrics.contentBottomPadding(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Media Preview / Placeholder Container
                GestureDetector(
                  onTap: isLoading ? null : _pickImage,
                  child: Container(
                    height: 260,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: StitchColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: StitchColors.outlineVariant.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    child: _selectedImageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(21),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(
                                  _selectedImageBytes!,
                                  fit: BoxFit.cover,
                                ),
                                Positioned(
                                  bottom: 12,
                                  right: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.photo_library_outlined,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                        Gap(6),
                                        Text(
                                          'Ganti Foto',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Column(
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
                                'Sentuh untuk memilih gambar',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: StitchColors.onSurface,
                                ),
                              ),
                              const Gap(4),
                              const Text(
                                'JPG, PNG, atau WEBP (Maksimal 5MB)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: StitchColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                const Gap(20),

                // Caption Field
                AppTextField(
                  controller: _captionController,
                  labelText: 'Caption & Hashtag',
                  hintText: 'Tulis caption keren Anda... (#travel #tech)',
                  maxLines: 4,
                  maxLength: 500,
                  prefixIcon: const Icon(Icons.edit_note_outlined),
                ),

                const Gap(24),

                AppButton(
                  text: 'Publikasikan Postingan',
                  icon: Icons.send_rounded,
                  isLoading: isLoading,
                  onPressed: _createPost,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
