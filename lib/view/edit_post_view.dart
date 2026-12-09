import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/app_text_field.dart';

class EditPostView extends StatefulWidget {
  final PostModel post;

  const EditPostView({super.key, required this.post});

  @override
  State<EditPostView> createState() => _EditPostViewState();
}

class _EditPostViewState extends State<EditPostView> {
  late final TextEditingController _captionController;
  final ImagePicker _picker = ImagePicker();

  XFile? _newImage;
  Uint8List? _newImageBytes;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController(text: widget.post.caption);
  }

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

    final bytes = await image.readAsBytes();
    setState(() {
      _newImage = image;
      _newImageBytes = bytes;
    });
  }

  Future<void> _saveChanges() async {
    final user = context.read<LoginViewModel>().user;
    if (user == null) return;

    final userId = int.tryParse(user.id) ?? 0;
    final caption = _captionController.text.trim();

    setState(() => _isLoading = true);

    String? fileName = _newImage?.name;
    if (_newImage != null && (fileName == null || !fileName.contains('.'))) {
      fileName = 'post.jpg';
    }

    final success = await context.read<PostViewModel>().updatePost(
          userId: userId,
          postId: widget.post.id,
          caption: caption,
          imagePath: _newImage?.path,
          imageBytes: _newImageBytes,
          imageName: fileName,
        );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Postingan berhasil diperbarui.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      Navigator.pop(context, true);
    } else {
      final error = context.read<PostViewModel>().errorMessage ??
          'Gagal memperbarui postingan.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            error,
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        title: const Text(
          'Edit Postingan',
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
                // Preview Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 240,
                    width: double.infinity,
                    color: StitchColors.surfaceContainerLowest,
                    child: _newImageBytes != null
                        ? Image.memory(
                            _newImageBytes!,
                            fit: BoxFit.cover,
                          )
                        : (widget.post.fullImageUrl.isNotEmpty
                            ? Image.network(
                                widget.post.fullImageUrl,
                                fit: BoxFit.cover,
                                webHtmlElementStrategy:
                                    WebHtmlElementStrategy.fallback,
                              )
                            : const Center(
                                child: Text(
                                  'Tidak ada gambar',
                                  style: TextStyle(
                                    color: StitchColors.onSurfaceVariant,
                                  ),
                                ),
                              )),
                  ),
                ),
                const Gap(12),

                // Button Ganti Gambar
                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _pickImage,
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
                  label: const Text('Ganti Gambar (Opsional)'),
                ),

                const Gap(20),

                // Caption
                AppTextField(
                  controller: _captionController,
                  labelText: 'Caption',
                  hintText: 'Tulis caption...',
                  maxLines: 4,
                  maxLength: 500,
                  prefixIcon: const Icon(Icons.edit_note_outlined),
                ),

                const Gap(24),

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
