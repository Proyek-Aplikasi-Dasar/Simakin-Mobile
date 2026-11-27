import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/presensi_provider.dart';
import '../models/presensi_model.dart';
import '../services/presensi_service.dart';
import '../theme/app_theme.dart';
import '../widgets/figma_ui.dart';

/// PresensiScreen — Screen utama Presensi Harian PKL.
///
/// Menampilkan:
/// - Header info presensi hari ini (tanggal + shift kerja)
/// - Pilihan status kehadiran: Hadir / Izin / Sakit / Libur
/// - Form dinamis sesuai status yang dipilih:
///   • Hadir  → foto selfie (kamera) + lokasi GPS
///   • Izin   → upload surat izin PKL + alasan
///   • Sakit  → upload surat dokter + keluhan
///   • Libur  → keterangan (wajib di API)
/// - Tombol submit presensi → POST /api/absensi lewat [PresensiProvider].
///
/// Presensi hanya sekali sehari (jam masuk dicatat server).
class PresensiScreen extends StatefulWidget {
  const PresensiScreen({super.key});

  @override
  State<PresensiScreen> createState() => _PresensiScreenState();
}

class _PresensiScreenState extends State<PresensiScreen> {
  // ─── Form State ─────────────────────────────────────────────────────────────
  String _selectedStatus = 'hadir'; // default
  UploadFile? _foto; // foto selfie (bytes) untuk status hadir
  UploadFile? _berkas; // surat izin / sakit
  final TextEditingController _keteranganController = TextEditingController();

  bool get _hasFoto => _foto != null;
  bool get _hasSuratFile => _berkas != null;
  String? get _suratFileName => _berkas?.filename;

  // Lokasi GPS (geolocator)
  double? _lat;
  double? _lng;
  bool _gpsLoading = false;
  String? _gpsError;

  // Validasi
  bool _showValidationError = false;

  static const int _maxUploadBytes = 5 * 1024 * 1024; // batas API: 5MB

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PresensiProvider>().loadPresensi();
      _ambilLokasi();
    });
  }

  @override
  void dispose() {
    _keteranganController.dispose();
    super.dispose();
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  String get _todayFormatted {
    final now = DateTime.now();
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    const hari = [
      'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
    ];
    return '${hari[now.weekday - 1]}, ${now.day} ${bulan[now.month - 1]} ${now.year}';
  }

  bool get _isFormValid {
    final adaKeterangan = _keteranganController.text.trim().isNotEmpty;
    if (_selectedStatus == 'hadir') return _hasFoto && _lat != null;
    if (_selectedStatus == 'izin' || _selectedStatus == 'sakit') {
      return _hasSuratFile && adaKeterangan;
    }
    // libur: API mewajibkan keterangan
    return adaKeterangan;
  }

  // ─── Actions ────────────────────────────────────────────────────────────────

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: error ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: error ? 4 : 2),
      ),
    );
  }

  /// Ambil lokasi GPS sekarang (minta izin jika perlu).
  Future<void> _ambilLokasi() async {
    setState(() {
      _gpsLoading = true;
      _gpsError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('GPS / layanan lokasi belum aktif.');
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw Exception('Izin lokasi ditolak. Aktifkan izin lokasi untuk presensi.');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _gpsError = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _gpsLoading = false);
    }
  }

  /// Ambil foto selfie dari kamera (di web: ambil/pilih gambar).
  Future<void> _ambilFoto() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1080,
        imageQuality: 70,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > _maxUploadBytes) {
        _snack('Ukuran foto maksimal 5MB.', error: true);
        return;
      }
      final name = x.name.toLowerCase().endsWith('.png')
          ? x.name
          : 'selfie_${DateTime.now().millisecondsSinceEpoch}.jpg';
      setState(() => _foto = UploadFile(bytes, name));
      _snack('Foto selfie berhasil diambil ✓');
    } catch (e) {
      _snack('Gagal membuka kamera: $e', error: true);
    }
  }

  /// Pilih surat izin / sakit (pdf, jpg, png maks. 5MB).
  Future<void> _pilihBerkas() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );
      final file = result?.files.firstOrNull;
      if (file == null || file.bytes == null) return;
      if (file.size > _maxUploadBytes) {
        _snack('Ukuran berkas maksimal 5MB.', error: true);
        return;
      }
      setState(() => _berkas = UploadFile(file.bytes!, file.name));
    } catch (e) {
      _snack('Gagal memilih berkas: $e', error: true);
    }
  }

  Future<void> _submit() async {
    if (!_isFormValid) {
      setState(() => _showValidationError = true);
      if (_selectedStatus == 'hadir' && _lat == null) {
        _snack(_gpsError ?? 'Lokasi GPS belum didapat.', error: true);
      }
      return;
    }
    setState(() => _showValidationError = false);

    final provider = context.read<PresensiProvider>();
    final keterangan = _keteranganController.text.trim();
    final success = await provider.submitPresensi(
      statusKehadiran: _selectedStatus,
      foto: _selectedStatus == 'hadir' ? _foto : null,
      berkas: (_selectedStatus == 'izin' || _selectedStatus == 'sakit')
          ? _berkas
          : null,
      keterangan: keterangan.isEmpty ? null : keterangan,
      latitude: _lat,
      longitude: _lng,
    );

    if (!mounted) return;
    if (success) {
      _showSuccessDialog();
    } else {
      _snack(provider.errorMessage ?? 'Gagal mengirim presensi.', error: true);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.success,
                  size: 44,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Presensi Terkirim!',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Presensi harian kamu hari ini berhasil dicatat. Tetap semangat PKL-nya! 💪',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                  ),
                  child: Text(
                    'Oke, Tutup',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Consumer<PresensiProvider>(
      builder: (context, provider, _) {
        // Jika sudah presensi hari ini, tampilkan halaman konfirmasi
        if (provider.sudahPresensiHariIni) {
          return _buildSudahPresensiView(provider.presensiHariIni!);
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: _buildAppBar(),
          body: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: provider.loadPresensi,
                  child: _buildForm(provider),
                ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return PageAppBar(title: 'Presensi Harian');
  }

  Widget _buildForm(PresensiProvider provider) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (provider.errorMessage != null && !provider.isSubmitting) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: Text(
                provider.errorMessage!,
                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.error),
              ),
            ),
            const SizedBox(height: 12),
          ],
          // 1. Info Card Presensi Hari Ini
          _buildInfoCard(provider),
          const SizedBox(height: 16),

          // 2. Status Kehadiran
          _buildStatusKehadiranSection(),
          const SizedBox(height: 16),

          // 3. Konten dinamis sesuai status
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.05),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: _buildDynamicContent(),
          ),
          const SizedBox(height: 24),

          // 4. Tombol Submit
          _buildSubmitButton(provider),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ── Info Card Presensi Hari Ini ───────────────────────────────────────────

  Widget _buildInfoCard(PresensiProvider provider) {
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: IconBubble + judul + waktu buka
          Row(
            children: [
              IconBubble(
                icon: LucideIcons.calendarCheck,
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
                    Text('Presensi Hari Ini', style: AppText.bodyMdSemibold),
                    const SizedBox(height: 2),
                    Text(
                      'Dibuka 07:20 — 11:00 WIB, sekali sehari',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.borderSubtle),
          const SizedBox(height: 14),
          // Chip tanggal & shift
          Row(
            children: [
              Expanded(
                child: _buildInfoChip(
                  icon: LucideIcons.calendarDays,
                  label: 'Tanggal',
                  value: _todayFormatted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInfoChip(
                  icon: LucideIcons.clock,
                  label: 'Shift Kerja 🔒',
                  value: provider.shiftLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: AppColors.textTertiary),
              const SizedBox(width: 4),
              Text(label, style: AppText.caption),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: AppText.labelMdSemibold),
        ],
      ),
    );
  }

  // ── Status Kehadiran ──────────────────────────────────────────────────────

  Widget _buildStatusKehadiranSection() {
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: 'Status Kehadiran',
                        style: AppText.bodyMdSemibold,
                      ),
                      TextSpan(
                        text: '  *Wajib',
                        style: AppText.caption.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatusChip('hadir', LucideIcons.userRoundCheck, 'Hadir'),
              const SizedBox(width: 8),
              _buildStatusChip('izin', LucideIcons.fileText, 'Izin'),
              const SizedBox(width: 8),
              _buildStatusChip('sakit', LucideIcons.thermometer, 'Sakit'),
              const SizedBox(width: 8),
              _buildStatusChip('libur', LucideIcons.umbrella, 'Libur'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String value, IconData icon, String label) {
    final isSelected = _selectedStatus == value;
    // Warna per status sesuai token Figma
    final Color activeColor;
    final Color activeBg;
    switch (value) {
      case 'hadir':
        activeColor = AppColors.brand;
        activeBg = AppColors.brandMuted;
        break;
      case 'izin':
        activeColor = const Color(0xFF0369A1); // sky/700
        activeBg = const Color(0xFFE0F2FE); // sky/100
        break;
      case 'sakit':
        activeColor = AppColors.error;
        activeBg = AppColors.errorLight;
        break;
      default: // libur
        activeColor = AppColors.textSecondary;
        activeBg = AppColors.surfaceSubtle;
    }

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedStatus = value;
            _showValidationError = false;
            _foto = null;
            _berkas = null;
            _keteranganController.clear();
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: isSelected ? activeColor : AppColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? activeColor : AppColors.iconDefault,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: AppText.captionSemibold.copyWith(
                  color: isSelected ? activeColor : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Dynamic Content ───────────────────────────────────────────────────────

  Widget _buildDynamicContent() {
    switch (_selectedStatus) {
      case 'hadir':
        return _buildHadirContent();
      case 'izin':
        return _buildIzinContent();
      case 'sakit':
        return _buildSakitContent();
      case 'libur':
        return _buildLiburContent();
      default:
        return const SizedBox.shrink();
    }
  }

  // ── Hadir: Foto Selfie ────────────────────────────────────────────────────

  Widget _buildHadirContent() {
    return _buildCard(
      key: const ValueKey('hadir'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(
            'Bukti Foto Selfie Kehadiran',
            isWajib: false,
            subtitle: 'Ambil foto langsung di lokasi / di tempat PKL.',
          ),
          const SizedBox(height: 14),
          // Area foto
          GestureDetector(
            onTap: _ambilFoto,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: _hasFoto
                    ? AppColors.successLight
                    : const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: _showValidationError && !_hasFoto
                    ? Border.all(color: AppColors.error, width: 2)
                    : Border.all(color: Colors.transparent),
              ),
              clipBehavior: Clip.antiAlias,
              child: _hasFoto
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(_foto!.bytes, fit: BoxFit.cover),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: double.infinity,
                            color: Colors.black54,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'Ketuk untuk mengambil ulang',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(color: Colors.white, fontSize: 11),
                            ),
                          ),
                        ),
                      ],
                    )
                  : _hasFoto
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.success, size: 48),
                        const SizedBox(height: 10),
                        Text(
                          'Foto selfie berhasil diambil!',
                          style: GoogleFonts.poppins(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ketuk untuk mengambil ulang',
                          style: GoogleFonts.poppins(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.camera_alt_rounded,
                              color: Colors.white70, size: 30),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Ketuk untuk Ambil Selfie',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pastikan wajah terlihat jelas & cahaya cukup',
                          style: GoogleFonts.poppins(
                            color: Colors.white60,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          if (_showValidationError && !_hasFoto) ...[
            const SizedBox(height: 6),
            _buildValidationText('Foto selfie wajib diambil'),
          ],
          const SizedBox(height: 14),
          // Info koordinat GPS
          _buildGpsInfo(),
        ],
      ),
    );
  }

  // ── Izin: Upload Surat ────────────────────────────────────────────────────

  Widget _buildIzinContent() {
    return _buildCard(
      key: const ValueKey('izin'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(
            'Surat Keterangan / Izin PKL',
            isWajib: true,
            subtitle:
                'Unggah bukti surat izin resmi atau surat dari orang tua/pihak terkait.',
          ),
          const SizedBox(height: 14),
          _buildFileUploadArea(
            isError: _showValidationError && !_hasSuratFile,
            onTap: _pilihBerkas,
          ),
          const SizedBox(height: 14),
          _buildKeteranganField(
            label: 'Keterangan / Alasan Izin',
            isWajib: true,
            hint: 'Tuliskan alasan izin dengan jelas, contoh: menghadiri...',
            maxLength: 255,
            isError: _showValidationError &&
                _keteranganController.text.trim().isEmpty,
          ),
        ],
      ),
    );
  }

  // ── Sakit: Upload Surat Dokter + Keluhan ──────────────────────────────────

  Widget _buildSakitContent() {
    return _buildCard(
      key: const ValueKey('sakit'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(
            'Surat Keterangan Sakit',
            isWajib: true,
            subtitle: 'Unggah surat keterangan dokter / puskesmas / rumah sakit.',
          ),
          const SizedBox(height: 14),
          _buildFileUploadArea(
            isError: _showValidationError && !_hasSuratFile,
            onTap: _pilihBerkas,
          ),
          const SizedBox(height: 14),
          _buildKeteranganField(
            label: 'Keluhan Sakit / Diagnosis',
            isWajib: true,
            hint: 'Tuliskan keluhan, contoh: demam dan batuk, ...',
            maxLength: 255,
            isError: _showValidationError &&
                _keteranganController.text.trim().isEmpty,
          ),
        ],
      ),
    );
  }

  // ── Libur: Keterangan Opsional ────────────────────────────────────────────

  Widget _buildLiburContent() {
    return _buildCard(
      key: const ValueKey('libur'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.menuGray,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.beach_access_rounded,
                    color: AppColors.textSecondary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hari Libur',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Itu santai, format ini minta mitra untuk kamu!',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 16, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tanpa foto & dokumen. Presensi cukup dikirim tanpa swafoto atau berkas.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _buildKeteranganField(
            label: 'Keterangan Libur',
            isWajib: true,
            hint:
                'Contoh: libur karena jadwal pelatihan di pembimbing / industri...',
            maxLength: 255,
            isError: _showValidationError &&
                _keteranganController.text.trim().isEmpty,
          ),
        ],
      ),
    );
  }

  // ── Submit Button ──────────────────────────────────────────────────────────

  Widget _buildSubmitButton(PresensiProvider provider) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: provider.isSubmitting ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.brand.withOpacity(0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
          elevation: 0,
          minimumSize: const Size.fromHeight(48),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (provider.isSubmitting) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Text('Mengirim...', style: AppText.bodyMdSemibold.copyWith(color: Colors.white)),
            ] else ...[
              const Icon(LucideIcons.send, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text('Presensi Sekarang', style: AppText.bodyMdSemibold.copyWith(color: Colors.white)),
            ],
          ],
        ),
      ),
    );
  }

  // ── Sudah Presensi View ───────────────────────────────────────────────────

  Widget _buildSudahPresensiView(PresensiModel presensi) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Success banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF047857), Color(0xFF10B981)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.success.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle_rounded,
                        color: Colors.white, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Presensi Hari Ini Terkirim',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          'Dikirim pukul ${presensi.dikirimPada ?? '-'}',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Detail presensi
            _buildCard(
              key: const ValueKey('detail'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detail Presensi',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildDetailRow('Tanggal',
                      PresensiProvider.formatTanggalDisplay(presensi.tanggal)),
                  _buildDetailRow(
                      'Status', _statusLabel(presensi.statusKehadiran)),
                  if (presensi.shiftKerja != null)
                    _buildDetailRow('Shift Kerja', presensi.shiftKerja!),
                  if (presensi.jamMasuk != null)
                    _buildDetailRow(
                        'Jam Masuk', '${presensi.jamMasuk} WIB'),
                  if (presensi.alamatLokasi != null)
                    _buildDetailRow('Lokasi', presensi.alamatLokasi!),
                  if (presensi.latitude != null)
                    _buildDetailRow('Koordinat',
                        '${presensi.latitude!.toStringAsFixed(4)}, ${presensi.longitude!.toStringAsFixed(4)}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            ': ',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'hadir':
        return '● Hadir';
      case 'izin':
        return '📋 Izin';
      case 'sakit':
        return '🤒 Sakit';
      default:
        return '🏖 Libur';
    }
  }

  // ── Reusable Widgets ──────────────────────────────────────────────────────

  Widget _buildCard({required Widget child, required Key key}) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: AppShadow.xs,
      ),
      child: child,
    );
  }

  Widget _buildSectionTitle(
    String title, {
    required bool isWajib,
    String? subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: title,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              if (isWajib)
                TextSpan(
                  text: ' *',
                  style: GoogleFonts.poppins(
                    color: AppColors.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFileUploadArea({
    required bool isError,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              color: isError
                  ? AppColors.errorLight
                  : _hasSuratFile
                      ? AppColors.successLight
                      : AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isError
                    ? AppColors.error
                    : _hasSuratFile
                        ? AppColors.success
                        : AppColors.border,
                width: isError ? 1.5 : 1,
                style: _hasSuratFile
                    ? BorderStyle.solid
                    : BorderStyle.solid,
              ),
            ),
            child: _hasSuratFile
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          color: AppColors.success, size: 36),
                      const SizedBox(height: 8),
                      Text(
                        _suratFileName ?? 'File terunggah',
                        style: GoogleFonts.poppins(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Berkas Tersimpan',
                        style: GoogleFonts.poppins(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        size: 36,
                        color: isError
                            ? AppColors.error
                            : AppColors.textTertiary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Unggah File',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isError
                              ? AppColors.error
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'PDF, JPG, PNG • Maks. 5MB',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (_hasSuratFile) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded,
                      size: 14, color: AppColors.success),
                  const SizedBox(width: 4),
                  Text(
                    'Berkas Tersimpan',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppColors.success,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: onTap,
                child: Text(
                  '↑ Upload Ulang',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (isError) ...[
          const SizedBox(height: 6),
          _buildValidationText('File surat wajib diunggah'),
        ],
      ],
    );
  }

  Widget _buildKeteranganField({
    required String label,
    required bool isWajib,
    required String hint,
    required int maxLength,
    required bool isError,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: label,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
              if (isWajib)
                TextSpan(
                  text: ' *Wajib',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppColors.error,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _keteranganController,
          maxLines: 3,
          maxLength: maxLength,
          onChanged: (_) {
            if (_showValidationError) setState(() {});
          },
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textTertiary,
            ),
            filled: true,
            fillColor: isError ? AppColors.errorLight : AppColors.surfaceVariant,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isError ? AppColors.error : AppColors.border,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isError ? AppColors.error : AppColors.border,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: isError ? AppColors.error : AppColors.primary,
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.all(14),
            counterStyle: GoogleFonts.poppins(
              fontSize: 10,
              color: AppColors.textTertiary,
            ),
          ),
        ),
        if (isError) ...[
          _buildValidationText(
              isWajib ? 'Keterangan wajib diisi' : ''),
        ],
      ],
    );
  }

  Widget _buildGpsInfo() {
    final ok = _lat != null && _lng != null;
    final String title;
    final String sub;
    if (_gpsLoading) {
      title = 'Mencari lokasi GPS...';
      sub = 'Pastikan GPS aktif & izin lokasi diberikan';
    } else if (ok) {
      title = 'Lokasi terdeteksi';
      sub = '${_lat!.toStringAsFixed(6)}, ${_lng!.toStringAsFixed(6)}';
    } else {
      title = 'Lokasi belum didapat';
      sub = _gpsError ?? 'Ketuk Ulangi untuk mencoba lagi';
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ok
            ? AppColors.successLight
            : (_showValidationError && !ok)
                ? AppColors.errorLight
                : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: ok
              ? AppColors.successBorder
              : (_showValidationError && !ok)
                  ? AppColors.errorBorder
                  : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            ok ? LucideIcons.mapPin : LucideIcons.mapPinOff,
            size: 18,
            color: ok ? AppColors.success : AppColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.labelMdSemibold.copyWith(
                  color: ok ? AppColors.success : AppColors.textPrimary,
                )),
                Text(sub, style: AppText.caption),
              ],
            ),
          ),
          if (_gpsLoading)
            const SizedBox(
              width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brand),
            )
          else if (ok)
            StatusChip(label: '✓ GPS', tone: ChipTone.success)
          else
            GestureDetector(
              onTap: _ambilLokasi,
              child: Text(
                'Ulangi',
                style: AppText.labelMdSemibold.copyWith(color: AppColors.brand),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildValidationText(String msg) {
    if (msg.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 13, color: AppColors.error),
          const SizedBox(width: 4),
          Text(
            msg,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: AppColors.error,
            ),
          ),
        ],
      ),
    );
  }
}
