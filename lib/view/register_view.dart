import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/viewmodel/register_viewmodel.dart';
import 'package:ziesocial/widget/app_button.dart';
import 'package:ziesocial/widget/app_text_field.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final name = _nameController.text.trim();
    final password = _passwordController.text;

    // Validasi input
    if (username.isEmpty ||
        email.isEmpty ||
        name.isEmpty ||
        password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            'Username, email, nama, dan password wajib diisi.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );
      return;
    }

    if (!RegExp(r'^[a-zA-Z0-9._]{3,30}$').hasMatch(username)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'Username 3-30 karakter, hanya huruf, angka, titik, dan underscore.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    if (!email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'Format email tidak valid.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'Password minimal 6 karakter.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    final success = await context.read<RegisterViewModel>().register(
      username: username,
      email: email,
      name: name,
      password: password,
    );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: Text(
            context.read<RegisterViewModel>().successMessage ??
                'Registrasi berhasil! Silakan login.',
            style: const TextStyle(color: StitchColors.onSurface),
          ),
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          settings: const RouteSettings(name: ShellRouteNames.login),
          builder: (context) => const LoginView(),
        ),
      );
    } else {
      final errorMessage = context.read<RegisterViewModel>().errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            errorMessage ?? 'Registrasi gagal.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<RegisterViewModel>().isLoading;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: StitchColors.onSurface),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  settings: const RouteSettings(name: ShellRouteNames.login),
                  builder: (context) => const LoginView(),
                ),
              );
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: StitchColors.surfaceContainer.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: StitchColors.outlineVariant.withValues(alpha: 0.35),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: StitchColors.fabGradient,
                          boxShadow: [
                            BoxShadow(
                              color: StitchColors.secondaryContainer
                                  .withValues(alpha: 0.4),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.person_add_alt_1,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    const Gap(16),
                    const Text(
                      'Buat Akun Baru',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: StitchColors.onSurface,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const Gap(6),
                    const Text(
                      'Bergabunglah bersama kreator lainnya di ZieSocial',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: StitchColors.onSurfaceVariant,
                      ),
                    ),
                    const Gap(28),

                    AppTextField(
                      controller: _usernameController,
                      labelText: 'Username',
                      prefixIcon: const Icon(Icons.alternate_email),
                    ),
                    const Gap(16),

                    AppTextField(
                      controller: _emailController,
                      labelText: 'Email',
                      keyboardType: TextInputType.emailAddress,
                      prefixIcon: const Icon(Icons.email_outlined),
                    ),
                    const Gap(16),

                    AppTextField(
                      controller: _nameController,
                      labelText: 'Nama Lengkap',
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                    const Gap(16),

                    AppTextField(
                      controller: _passwordController,
                      labelText: 'Password (min. 6 karakter)',
                      obscureText: true,
                      prefixIcon: const Icon(Icons.lock_outline),
                    ),
                    const Gap(24),

                    AppButton(
                      text: 'Daftar Sekarang',
                      isLoading: isLoading,
                      onPressed: _register,
                    ),
                    const Gap(16),

                    TextButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  settings: const RouteSettings(
                                    name: ShellRouteNames.login,
                                  ),
                                  builder: (context) => const LoginView(),
                                ),
                              );
                            },
                      child: const Text(
                        'Sudah punya akun? Login di sini',
                        style: TextStyle(
                          color: StitchColors.secondaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
