import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/profil_siswa_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/figma_ui.dart';

/// PengaturanAkunScreen — Halaman Pengaturan Akun sesuai desain Figma:
/// - Kartu Akun (Username/NIS read-only dengan ikon gembok)
/// - Kartu Ubah Kata Sandi (validasi 8+ karakter, huruf+angka, konfirmasi)
/// - Banner peringatan kuning saat ada perubahan yang belum disimpan
class PengaturanAkunScreen extends StatefulWidget {
  const PengaturanAkunScreen({super.key});

  @override
  State<PengaturanAkunScreen> createState() => _PengaturanAkunScreenState();
}

class _PengaturanAkunScreenState extends State<PengaturanAkunScreen> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _authService = AuthService();

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  bool _isSaving = false;
  bool _submitted = false;

  String? _currentError;
  String? _newError;
  String? _confirmError;

  bool get _hasUnsavedChanges =>
      _currentCtrl.text.isNotEmpty ||
      _newCtrl.text.isNotEmpty ||
      _confirmCtrl.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _currentCtrl.addListener(_onFieldChanged);
    _newCtrl.addListener(_onFieldChanged);
    _confirmCtrl.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _currentCtrl.removeListener(_onFieldChanged);
    _newCtrl.removeListener(_onFieldChanged);
    _confirmCtrl.removeListener(_onFieldChanged);
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (_submitted) {
      _validate(updateState: false);
    }
    setState(() {});
  }

  bool _validate({bool updateState = true}) {
    final current = _currentCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;

    String? errCurrent;
    String? errNew;
    String? errConfirm;

    if (current.trim().isEmpty) {
      errCurrent = 'Kata sandi saat ini wajib diisi.';
    }

    if (next.length < 8) {
      errNew = 'Kata sandi baru minimal 8 karakter.';
    }

    if (confirm != next || confirm.isEmpty) {
      errConfirm = 'Konfirmasi tidak sama dengan kata sandi baru.';
    }

    _currentError = errCurrent;
    _newError = errNew;
    _confirmError = errConfirm;

    if (updateState) setState(() {});
    return errCurrent == null && errNew == null && errConfirm == null;
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    if (!_validate()) return;

    setState(() => _isSaving = true);
    final error = await _authService.ubahPassword(
      currentPassword: _currentCtrl.text,
      newPassword: _newCtrl.text,
      confirmation: _confirmCtrl.text,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (error == null) {
      _currentCtrl.clear();
      _newCtrl.clear();
      _confirmCtrl.clear();
      setState(() {
        _submitted = false;
        _currentError = null;
        _newError = null;
        _confirmError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kata sandi berhasil diubah.',
            style: AppText.bodySm.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      if (error.toLowerCase().contains('saat ini')) {
        setState(() => _currentError = error);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error,
            style: AppText.bodySm.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profil = context.watch<ProfilSiswaProvider>().profil;
    final user = context.watch<AuthProvider>().currentUser;
    final nis = (profil?.nis ?? user?.nis ?? user?.username ?? '-').trim();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: const PageAppBar(title: 'Pengaturan Akun'),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_hasUnsavedChanges) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: AppColors.warningBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.circleAlert,
                      size: 20,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Perubahan belum disimpan. Ketuk Simpan Kata Sandi sebelum keluar.',
                        style: AppText.bodySm.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // ── Kartu 1: Akun ─────────────────────────────────────────────────
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeader(
                    icon: LucideIcons.userRound,
                    title: 'Akun',
                    subtitle: 'Username memakai NIS.',
                  ),
                  const SizedBox(height: 16),
                  Text('Username (NIS)', style: AppText.labelMdSemibold),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            nis.isEmpty ? '-' : nis,
                            style: AppText.bodyMdSemibold,
                          ),
                        ),
                        const Icon(
                          LucideIcons.lock,
                          size: 18,
                          color: AppColors.textPlaceholder,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Username tidak dapat diubah.',
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Kartu 2: Ubah Kata Sandi ──────────────────────────────────────
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeader(
                    icon: LucideIcons.keyRound,
                    title: 'Ubah Kata Sandi',
                    subtitle:
                        'Kata sandi awal sama dengan NIS. Ganti setelah login pertama.',
                  ),
                  const SizedBox(height: 16),
                  _PasswordField(
                    label: 'Kata Sandi Saat Ini',
                    hint: 'Masukkan kata sandi saat ini',
                    controller: _currentCtrl,
                    obscureText: _hideCurrent,
                    errorText: _currentError,
                    onToggleObscure: () =>
                        setState(() => _hideCurrent = !_hideCurrent),
                  ),
                  const SizedBox(height: 14),
                  _PasswordField(
                    label: 'Kata Sandi Baru',
                    hint: 'Minimal 8 karakter',
                    controller: _newCtrl,
                    obscureText: _hideNew,
                    helperText: 'Kombinasi huruf dan angka.',
                    errorText: _newError,
                    onToggleObscure: () => setState(() => _hideNew = !_hideNew),
                  ),
                  const SizedBox(height: 14),
                  _PasswordField(
                    label: 'Konfirmasi Kata Sandi Baru',
                    hint: 'Ulangi kata sandi baru',
                    controller: _confirmCtrl,
                    obscureText: _hideConfirm,
                    errorText: _confirmError,
                    onToggleObscure: () =>
                        setState(() => _hideConfirm = !_hideConfirm),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _simpan,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Simpan Kata Sandi',
                                  style: AppText.bodyMdSemibold.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  LucideIcons.send,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBubble(
          icon: icon,
          background: AppColors.brandSubtle,
          color: AppColors.brand,
          size: 40,
          iconSize: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.titleMdBold),
              const SizedBox(height: 2),
              Text(subtitle, style: AppText.caption),
            ],
          ),
        ),
      ],
    );
  }
}

class _PasswordField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final VoidCallback onToggleObscure;
  final String? helperText;
  final String? errorText;

  const _PasswordField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.obscureText,
    required this.onToggleObscure,
    this.helperText,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.labelMdSemibold),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscureText,
          style: AppText.bodyMd,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: hasError ? AppColors.errorLight : AppColors.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide: BorderSide(
                color: hasError ? AppColors.error : AppColors.borderStrong,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              borderSide: BorderSide(
                color: hasError ? AppColors.error : AppColors.brand,
                width: 1.5,
              ),
            ),
            suffixIcon: IconButton(
              onPressed: onToggleObscure,
              icon: Icon(
                obscureText ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 18,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: AppText.caption.copyWith(color: AppColors.error),
          ),
        ] else if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(helperText!, style: AppText.caption),
        ],
      ],
    );
  }
}
