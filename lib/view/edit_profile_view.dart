import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/user_model.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/profile_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/app_text_field.dart';
import 'package:ziesocial/widget/mention_suggestion_box.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class EditProfileView extends StatefulWidget {
  final UserModel user;

  const EditProfileView({super.key, required this.user});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;

  final ImagePicker _picker = ImagePicker();
  XFile? _newAvatar;
  Uint8List? _newAvatarBytes;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _usernameController = TextEditingController(text: widget.user.username);
    _bioController = TextEditingController(text: widget.user.bio);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? StitchColors.errorContainer
            : StitchColors.surfaceContainerHigh,
        content: Text(
          text,
          style: TextStyle(
            color: isError ? StitchColors.error : StitchColors.onSurface,
          ),
        ),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );

    if (image == null) return;

    final fileSize = await image.length();
    if (fileSize > 5 * 1024 * 1024) {
      if (!mounted) return;
      _showMessage('Ukuran foto profil maksimal 5MB.', isError: true);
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
      _showMessage('Format foto harus JPG, PNG, atau WEBP.', isError: true);
      return;
    }

    final bytes = await image.readAsBytes();
    if (!mounted) return;
    setState(() {
      _newAvatar = image;
      _newAvatarBytes = bytes;
    });
  }

  void _cancelNewAvatar() {
    setState(() {
      _newAvatar = null;
      _newAvatarBytes = null;
    });
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final bio = _bioController.text.trim();

    if (name.isEmpty || username.isEmpty) {
      _showMessage('Nama dan Username wajib diisi.', isError: true);
      return;
    }

    if (!RegExp(r'^[a-zA-Z0-9._]{3,30}$').hasMatch(username)) {
      _showMessage(
        'Username 3-30 karakter, hanya huruf, angka, titik, dan underscore.',
        isError: true,
      );
      return;
    }

    if (bio.length > 150) {
      _showMessage('Bio maksimal 150 karakter.', isError: true);
      return;
    }

    // Pastikan yang mengedit adalah pemilik akun yang sedang login
    final loggedIn = context.read<LoginViewModel>().user;
    if (loggedIn == null || loggedIn.id != widget.user.id) {
      _showMessage('Anda hanya dapat mengedit profil milik sendiri.',
          isError: true);
      return;
    }

    String? fileName = _newAvatar?.name;
    if (_newAvatar != null && (fileName == null || !fileName.contains('.'))) {
      fileName = 'avatar.jpg';
    }

    final userId = int.tryParse(widget.user.id) ?? 0;
    final freshProfile = await context.read<ProfileViewModel>().updateProfile(
          userId: userId,
          name: name,
          username: username,
          bio: bio,
          avatarPath: _newAvatar?.path,
          avatarBytes: _newAvatarBytes,
          avatarName: fileName,
          previousAvatar: widget.user.avatar,
        );

    if (!mounted) return;

    if (freshProfile != null) {
      final freshUser = freshProfile.user;
      context.read<LoginViewModel>().updateUser(freshUser);
      context.read<PostViewModel>().updateAuthorInPosts(freshUser);

      _showMessage('Profil berhasil diperbarui.');
      Navigator.pop(context, freshProfile);
    } else {
      final error = context.read<ProfileViewModel>().errorMessage ??
          'Gagal memperbarui profil.';
      _showMessage(error, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<ProfileViewModel>().isSaving;
    final currentAvatarUrl = widget.user.fullAvatarUrl;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        title: const Text(
          'Edit Profil',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          TextButton(
            onPressed: isSaving ? null : _saveProfile,
            child: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: StitchColors.secondaryContainer,
                    ),
                  )
                : const Text(
                    'Simpan',
                    style: TextStyle(
                      color: StitchColors.secondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const Gap(8),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                20,
                24,
                20,
                ShellLayoutMetrics.contentBottomPadding(context),
              ),
            children: [
              // ===== Kartu Foto Profil =====
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: _cardDecoration(),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: isSaving ? null : _pickAvatar,
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: StitchColors.storyRingGradient,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: StitchColors.surfaceContainer,
                              ),
                              child: UserAvatar(
                                radius: 52,
                                imageBytes: _newAvatarBytes,
                                imageUrl: currentAvatarUrl,
                                displayName: widget.user.name,
                                fontSize: 38,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: StitchColors.fabGradient,
                                border: Border.all(
                                  color: StitchColors.surfaceContainer,
                                  width: 3,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Gap(14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: isSaving ? null : _pickAvatar,
                          icon: const Icon(
                            Icons.photo_library_outlined,
                            size: 18,
                            color: StitchColors.secondaryContainer,
                          ),
                          label: const Text(
                            'Ganti Foto Profil',
                            style: TextStyle(
                              color: StitchColors.secondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_newAvatarBytes != null)
                          TextButton.icon(
                            onPressed: isSaving ? null : _cancelNewAvatar,
                            icon: const Icon(
                              Icons.close,
                              size: 18,
                              color: StitchColors.onSurfaceVariant,
                            ),
                            label: const Text(
                              'Batal',
                              style: TextStyle(
                                color: StitchColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (_newAvatarBytes != null)
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Text(
                          'Foto baru akan diunggah saat Anda menekan Simpan.',
                          style: TextStyle(
                            fontSize: 12,
                            color: StitchColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const Gap(20),

              // ===== Kartu Informasi Akun =====
              Container(
                padding: const EdgeInsets.all(20),
                decoration: _cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Informasi Akun',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: StitchColors.onSurface,
                      ),
                    ),
                    const Gap(16),
                    AppTextField(
                      controller: _nameController,
                      labelText: 'Nama Lengkap',
                      prefixIcon: const Icon(Icons.person_outline),
                      enabled: !isSaving,
                    ),
                    const Gap(14),
                    AppTextField(
                      controller: _usernameController,
                      labelText: 'Username',
                      prefixIcon: const Icon(Icons.alternate_email),
                      enabled: !isSaving,
                    ),
                    const Gap(14),
                    MentionSuggestionBox(
                      controller: _bioController,
                      currentUserId: int.tryParse(widget.user.id),
                    ),
                    AppTextField(
                      controller: _bioController,
                      labelText: 'Bio',
                      hintText: 'Tulis bio singkat...',
                      prefixIcon: const Icon(Icons.info_outline),
                      maxLines: 3,
                      maxLength: 150,
                      enabled: !isSaving,
                    ),
                    const Gap(6),
                    Row(
                      children: [
                        const Icon(
                          Icons.mail_outline,
                          size: 16,
                          color: StitchColors.onSurfaceVariant,
                        ),
                        const Gap(8),
                        Expanded(
                          child: Text(
                            widget.user.email.isNotEmpty
                                ? widget.user.email
                                : 'Email tidak tersedia',
                            style: const TextStyle(
                              fontSize: 13,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Gap(28),

              AppButton(
                text: 'Simpan Perubahan',
                icon: Icons.check_rounded,
                isLoading: isSaving,
                onPressed: _saveProfile,
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: StitchColors.surfaceContainer.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: StitchColors.outlineVariant.withValues(alpha: 0.3),
      ),
    );
  }
}
