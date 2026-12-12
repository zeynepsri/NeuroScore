import 'package:flutter/material.dart';

import 'theme/app_theme.dart';

import 'services/auth_service.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  final _pass2Controller = TextEditingController();

  bool _loading = false;
  bool _obscure1 = true;
  bool _obscure2 = true;

  static const Color bg = AppColors.bg;
  static const Color panel = AppColors.card;
  static const Color accent = AppColors.accent;
  static const Color textMuted = AppColors.muted;

  void _snack(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: panel));
  }

  InputDecoration _inputDecoration(String label, {IconData? icon}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: textMuted),
      filled: true,
      fillColor: panel,
      prefixIcon: icon == null ? null : Icon(icon, color: accent),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: accent, width: 2),
      ),
    );
  }

  Future<void> _signUp() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final pass = _passController.text;
    final pass2 = _pass2Controller.text;

    if (name.isEmpty || email.isEmpty || pass.isEmpty || pass2.isEmpty) {
      _snack('Tüm alanları doldurun.');
      return;
    }
    if (pass != pass2) {
      _snack('Şifreler uyuşmuyor.');
      return;
    }
    if (pass.length < 8) {
      _snack('Şifre en az 8 karakter olmalı.');
      return;
    }

    setState(() => _loading = true);
    try {
      // Ad, kullanıcı metadata'sına yazılır; veritabanındaki tetikleyici
      // bundan `profiles` satırını oluşturur.
      final signedIn = await AuthService.instance.signUp(
        name: name,
        email: email,
        password: pass,
      );

      _snack(
        signedIn
            ? 'Kayıt başarılı ✅'
            : 'Kayıt başarılı. E-postandaki bağlantıyla hesabını doğrula, sonra giriş yap.',
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      _snack(AuthService.instance.readableError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    _pass2Controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              children: [
                Container(
                  height: height * 0.22,
                  width: double.infinity,
                  decoration: const BoxDecoration(color: AppColors.bg),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: panel,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accent.withValues(alpha: 0.9),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.psychology,
                        size: 72,
                        color: accent,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                const Text(
                  "NeuroScore",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Kayıt Ol",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textMuted,
                  ),
                ),

                const SizedBox(height: 22),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: _inputDecoration(
                              'Ad Soyad',
                              icon: Icons.person_outline,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            style: const TextStyle(color: Colors.white),
                            decoration: _inputDecoration(
                              'E-posta',
                              icon: Icons.mail_outline,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _passController,
                            obscureText: _obscure1,
                            style: const TextStyle(color: Colors.white),
                            decoration:
                                _inputDecoration(
                                  'Şifre',
                                  icon: Icons.lock_outline,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    onPressed: () =>
                                        setState(() => _obscure1 = !_obscure1),
                                    icon: Icon(
                                      _obscure1
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      color: textMuted,
                                    ),
                                  ),
                                ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _pass2Controller,
                            obscureText: _obscure2,
                            style: const TextStyle(color: Colors.white),
                            decoration:
                                _inputDecoration(
                                  'Şifre Yeniden',
                                  icon: Icons.lock_outline,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    onPressed: () =>
                                        setState(() => _obscure2 = !_obscure2),
                                    icon: Icon(
                                      _obscure2
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      color: textMuted,
                                    ),
                                  ),
                                ),
                          ),

                          const SizedBox(height: 18),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _loading ? null : _signUp,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: Colors.black,
                                disabledBackgroundColor: accent.withValues(
                                  alpha: 0.9,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                              child: _loading
                                  ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black,
                                      ),
                                    )
                                  : const Text(
                                      'Kayıt Ol',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.pop(context),
                            child: Text(
                              "Zaten hesabın var mı? Giriş yap",
                              style: TextStyle(
                                color: accent.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
