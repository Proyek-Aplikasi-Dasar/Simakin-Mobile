import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/profil_siswa_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/figma_ui.dart';

/// Kumpulan layar Detail Profil Siswa sesuai desain Figma:
/// 1. [DetailDataPribadiScreen]
/// 2. [DetailDataPerusahaanScreen]
/// 3. [DetailDataOrangTuaScreen]

// ─── 1. Detail Data Pribadi ──────────────────────────────────────────────────

class DetailDataPribadiScreen extends StatelessWidget {
  const DetailDataPribadiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: const PageAppBar(title: 'Detail Data Pribadi'),
      body: Consumer2<AuthProvider, ProfilSiswaProvider>(
        builder: (context, auth, profilProv, _) {
          final profil = profilProv.profil;
          final user = auth.currentUser;
          final nama = _orDash(profil?.name ?? user?.name);
          final nis = _orDash(profil?.nis ?? user?.nis);
          final kelas = _orDash(profil?.kelas ?? user?.kelas);
          final prodi = profil?.jurusan != null
              ? (profil!.jurusan!.kode != null &&
                      profil.jurusan!.kode!.isNotEmpty
                  ? '${profil.jurusan!.nama} (${profil.jurusan!.kode})'
                  : profil.jurusan!.nama)
              : '-';

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _ProfilSummaryCard(
                  nama: nama,
                  nis: nis,
                  kelas: kelas,
                  terverifikasi: profil?.terkonfirmasi ?? true,
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _CardHeader(
                        icon: LucideIcons.userRound,
                        title: 'Informasi Pribadi Siswa',
                        subtitle: 'Biodata lengkap sesuai Dapodik',
                      ),
                      const SizedBox(height: 16),
                      _ReadOnlyField(label: 'NAMA LENGKAP', value: nama),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'NOMOR INDUK SISWA (NIS)',
                        value: nis,
                      ),
                      const SizedBox(height: 12),
                      const _ReadOnlyField(
                        label: 'NOMOR INDUK SISWA NASIONAL (NISN)',
                        value: '-',
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        children: [
                          Expanded(
                            child: _ReadOnlyField(
                              label: 'TEMPAT LAHIR',
                              value: '-',
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: _ReadOnlyField(
                              label: 'TANGGAL LAHIR',
                              value: '-',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _ReadOnlyField(label: 'KELAS', value: kelas),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ReadOnlyField(
                              label: 'JENIS KELAMIN',
                              value: _formatGender(profil?.jenisKelamin),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(label: 'PROGRAM STUDI', value: prodi),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'NO. HANDPHONE (WHATSAPP)',
                        value: _formatPhone(profil?.telp),
                        icon: LucideIcons.phone,
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'ALAMAT EMAIL SISWA',
                        value: _orDash(profil?.email),
                        icon: LucideIcons.mail,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── 2. Detail Data Perusahaan ───────────────────────────────────────────────

class DetailDataPerusahaanScreen extends StatefulWidget {
  const DetailDataPerusahaanScreen({super.key});

  @override
  State<DetailDataPerusahaanScreen> createState() =>
      _DetailDataPerusahaanScreenState();
}

class _DetailDataPerusahaanScreenState
    extends State<DetailDataPerusahaanScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prov = context.read<ProfilSiswaProvider>();
      if (prov.lokasiAktif == null) {
        prov.loadLokasiAktif();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: const PageAppBar(title: 'Detail Data Perusahaan'),
      body: Consumer2<AuthProvider, ProfilSiswaProvider>(
        builder: (context, auth, profilProv, _) {
          final profil = profilProv.profil;
          final user = auth.currentUser;
          final lokasi = profilProv.lokasiAktif;
          final nama = _orDash(profil?.name ?? user?.name);
          final nis = _orDash(profil?.nis ?? user?.nis);
          final kelas = _orDash(profil?.kelas ?? user?.kelas);

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _ProfilSummaryCard(
                  nama: nama,
                  nis: nis,
                  kelas: kelas,
                  terverifikasi: profil?.terkonfirmasi ?? true,
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _CardHeader(
                        icon: LucideIcons.building2,
                        title: 'Mitra Industri / DU/DI',
                        subtitle: 'Data Penempatan Magang',
                      ),
                      const SizedBox(height: 16),
                      _ReadOnlyField(
                        label: 'NAMA PERUSAHAAN',
                        value: _orDash(lokasi?['perusahaan']),
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'BIDANG USAHA & DIVISI',
                        value: _orDash(lokasi?['bidang']),
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'ALAMAT KANTOR DU/DI',
                        value: _orDash(lokasi?['alamat']),
                        icon: LucideIcons.mapPin,
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _CardHeader(
                        icon: LucideIcons.graduationCap,
                        title: 'Guru Pembimbing Sekolah',
                        subtitle: 'SMKN 1 Magelang',
                      ),
                      const SizedBox(height: 16),
                      _ReadOnlyField(
                        label: 'NAMA GURU PEMBIMBING',
                        value: _orDash(lokasi?['guru']),
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'NIP PEMBIMBING',
                        value: _orDash(lokasi?['nip']),
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'NO. HP / KONTAK SEKOLAH',
                        value: _formatPhone(lokasi?['telp_guru']),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── 3. Detail Data Orang Tua ────────────────────────────────────────────────

class DetailDataOrangTuaScreen extends StatelessWidget {
  const DetailDataOrangTuaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: const PageAppBar(title: 'Detail Data Orang Tua'),
      body: Consumer2<AuthProvider, ProfilSiswaProvider>(
        builder: (context, auth, profilProv, _) {
          final profil = profilProv.profil;
          final user = auth.currentUser;
          final nama = _orDash(profil?.name ?? user?.name);
          final nis = _orDash(profil?.nis ?? user?.nis);
          final kelas = _orDash(profil?.kelas ?? user?.kelas);

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _ProfilSummaryCard(
                  nama: nama,
                  nis: nis,
                  kelas: kelas,
                  terverifikasi: profil?.terkonfirmasi ?? true,
                ),
                const SizedBox(height: 16),
                SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _CardHeader(
                        icon: LucideIcons.userRound,
                        title: 'Data Orang Tua / Wali',
                        subtitle: 'Wali Terdaftar Siswa',
                      ),
                      const SizedBox(height: 16),
                      _ReadOnlyField(
                        label: 'NAMA LENGKAP ORANG TUA / WALI',
                        value: _orDash(profil?.namaOrtu),
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'NO. HANDPHONE (WHATSAPP)',
                        value: _formatPhone(profil?.telpOrtu),
                        icon: LucideIcons.phone,
                      ),
                      const SizedBox(height: 12),
                      _ReadOnlyField(
                        label: 'ALAMAT LENGKAP',
                        value: _orDash(profil?.alamatOrtu),
                        icon: LucideIcons.mapPin,
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.brandSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    border: Border.all(color: AppColors.brandBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const IconBubble(
                        icon: LucideIcons.shieldCheck,
                        background: AppColors.brandMuted,
                        color: AppColors.brand,
                        size: 32,
                        iconSize: 16,
                        radius: AppRadius.md,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Perubahan data wajib divalidasi oleh Tim Koordinator PKL dan Tata Usaha SMK Negeri 1 Magelang.',
                          style: AppText.bodySm.copyWith(
                            color: AppColors.brandHover,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── Shared UI Components ────────────────────────────────────────────────────

class _ProfilSummaryCard extends StatelessWidget {
  final String nama;
  final String nis;
  final String kelas;
  final bool terverifikasi;

  const _ProfilSummaryCard({
    required this.nama,
    required this.nis,
    required this.kelas,
    required this.terverifikasi,
  });

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.brandSubtle,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.userRound,
              color: AppColors.brand,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nama, style: AppText.titleMdBold),
                const SizedBox(height: 2),
                Text(
                  'NIS: $nis • Kelas $kelas',
                  style: AppText.bodySm,
                ),
                const SizedBox(height: 8),
                StatusChip(
                  label: terverifikasi
                      ? 'Data Terverifikasi Sekolah'
                      : 'Menunggu Verifikasi',
                  tone: terverifikasi ? ChipTone.success : ChipTone.warning,
                  icon: terverifikasi
                      ? LucideIcons.circleCheck
                      : LucideIcons.clock,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _CardHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: AppColors.brandSubtle,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.brand, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.bodyMdSemibold),
              Text(subtitle, style: AppText.caption),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final int maxLines;

  const _ReadOnlyField({
    required this.label,
    required this.value,
    this.icon,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppText.captionSemibold.copyWith(
            color: AppColors.textTertiary,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            crossAxisAlignment: maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Padding(
                  padding: EdgeInsets.only(top: maxLines > 1 ? 2 : 0),
                  child: Icon(icon, size: 16, color: AppColors.brand),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  value,
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodyMdSemibold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

String _orDash(String? value) {
  final trimmed = value?.trim() ?? '';
  return trimmed.isEmpty ? '-' : trimmed;
}

String _formatGender(String? jk) {
  if (jk == null || jk.isEmpty) return '-';
  final upper = jk.toUpperCase();
  if (upper == 'L' || upper.startsWith('LAKI')) return 'Laki-laki';
  if (upper == 'P' || upper.startsWith('PEREMPUAN')) return 'Perempuan';
  return jk;
}

String _formatPhone(String? raw) {
  final v = raw?.trim() ?? '';
  if (v.isEmpty || v == '-') return '-';
  if (v.startsWith('+')) return v;
  if (v.startsWith('0')) return '+62 ${v.substring(1)}';
  return '+62 $v';
}
