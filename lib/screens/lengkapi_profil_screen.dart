import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/master_models.dart';
import '../providers/auth_provider.dart';
import '../providers/profil_siswa_provider.dart';
import '../services/master_service.dart';

/// LengkapiProfilScreen — onboarding wajib siswa sebelum memakai fitur PKL.
///
/// Alur API: PUT /api/siswa/me/profil → PUT /api/siswa/me/konfirmasi.
/// Setelah konfirmasi, profil terkunci (perubahan hanya oleh admin) dan
/// router otomatis mengarahkan ke /home.
class LengkapiProfilScreen extends StatefulWidget {
  const LengkapiProfilScreen({super.key});

  @override
  State<LengkapiProfilScreen> createState() => _LengkapiProfilScreenState();
}

class _LengkapiProfilScreenState extends State<LengkapiProfilScreen> {
  static const _primary = Color(0xFF2563EB);
  static const _textDark = Color(0xFF1E293B);
  static const _textMuted = Color(0xFF64748B);

  final _formKey = GlobalKey<FormState>();
  final _master = MasterService();

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _kelasCtrl = TextEditingController();
  final _telpCtrl = TextEditingController();
  final _alamatCtrl = TextEditingController();
  final _namaOrtuCtrl = TextEditingController();
  final _telpOrtuCtrl = TextEditingController();
  final _alamatOrtuCtrl = TextEditingController();

  String? _jenisKelamin;
  int? _jurusanId;
  int? _gelombangId;

  List<JurusanModel> _jurusanList = [];
  List<GelombangModel> _gelombangList = [];
  bool _loadingMaster = true;
  String? _masterError;

  @override
  void initState() {
    super.initState();
    final p = context.read<ProfilSiswaProvider>().profil;
    if (p != null) {
      _nameCtrl.text = p.name;
      _emailCtrl.text = p.email ?? '';
      _kelasCtrl.text = p.kelas ?? '';
      _telpCtrl.text = p.telp ?? '';
      _alamatCtrl.text = p.alamat ?? '';
      _namaOrtuCtrl.text = p.namaOrtu ?? '';
      _telpOrtuCtrl.text = p.telpOrtu ?? '';
      _alamatOrtuCtrl.text = p.alamatOrtu ?? '';
      _jenisKelamin = (p.jenisKelamin == 'L' || p.jenisKelamin == 'P') ? p.jenisKelamin : null;
      _jurusanId = p.jurusan?.id;
      _gelombangId = p.gelombangId;
    }
    _loadMaster();
  }

  Future<void> _loadMaster() async {
    setState(() {
      _loadingMaster = true;
      _masterError = null;
    });
    try {
      final results = await Future.wait([_master.getJurusan(), _master.getGelombang()]);
      if (!mounted) return;
      setState(() {
        _jurusanList = results[0] as List<JurusanModel>;
        _gelombangList = results[1] as List<GelombangModel>;
        if (!_jurusanList.any((j) => j.id == _jurusanId)) _jurusanId = null;
        if (!_gelombangList.any((g) => g.id == _gelombangId)) _gelombangId = null;
      });
    } catch (e) {
      if (mounted) setState(() => _masterError = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loadingMaster = false);
    }
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl, _emailCtrl, _kelasCtrl, _telpCtrl,
      _alamatCtrl, _namaOrtuCtrl, _telpOrtuCtrl, _alamatOrtuCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Konfirmasi Profil', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text(
          'Setelah dikonfirmasi, data profil terkunci dan hanya bisa diubah oleh admin. Lanjutkan?',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cek Lagi')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya, Konfirmasi')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final provider = context.read<ProfilSiswaProvider>();
    final ok = await provider.simpanDanKonfirmasi({
      'name': _nameCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'jenis_kelamin': _jenisKelamin,
      'kelas': _kelasCtrl.text.trim(),
      'telp': _telpCtrl.text.trim(),
      'alamat': _alamatCtrl.text.trim(),
      'jurusan_id': _jurusanId,
      'gelombang_id': _gelombangId,
      'nama_ortu': _namaOrtuCtrl.text.trim(),
      'telp_ortu': _telpOrtuCtrl.text.trim(),
      'alamat_ortu': _alamatOrtuCtrl.text.trim(),
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Profil berhasil dikonfirmasi.' : (provider.errorMessage ?? 'Gagal menyimpan profil.')),
        backgroundColor: ok ? const Color(0xFF047857) : const Color(0xFFB91C1C),
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (ok && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.watch<ProfilSiswaProvider>().isSaving;
    final nis = context.watch<ProfilSiswaProvider>().profil?.nis;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('Lengkapi Profil',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 17, color: _textDark)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: true,
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout_rounded, size: 20),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _banner(nis),
            const SizedBox(height: 20),
            _section('Data Diri'),
            _field(_nameCtrl, 'Nama Lengkap', Icons.person_outline_rounded),
            _dropdown<String>(
              label: 'Jenis Kelamin',
              icon: Icons.wc_rounded,
              value: _jenisKelamin,
              items: const {'L': 'Laki-laki', 'P': 'Perempuan'},
              onChanged: (v) => setState(() => _jenisKelamin = v),
            ),
            _field(_emailCtrl, 'Email', Icons.email_outlined,
                keyboardType: TextInputType.emailAddress, validator: _validateEmail),
            _field(_telpCtrl, 'No. HP / WhatsApp', Icons.phone_outlined, keyboardType: TextInputType.phone),
            _field(_alamatCtrl, 'Alamat', Icons.location_on_outlined, maxLines: 2),
            const SizedBox(height: 8),
            _section('Data Akademik'),
            _field(_kelasCtrl, 'Kelas (mis. XI RPL 1)', Icons.class_outlined),
            if (_loadingMaster)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator(color: _primary)),
              )
            else if (_masterError != null)
              _errorBox(_masterError!)
            else ...[
              _dropdown<int>(
                label: 'Jurusan',
                icon: Icons.school_outlined,
                value: _jurusanId,
                items: {for (final j in _jurusanList) j.id: j.label},
                onChanged: (v) => setState(() => _jurusanId = v),
              ),
              _dropdown<int>(
                label: 'Gelombang PKL',
                icon: Icons.event_note_outlined,
                value: _gelombangId,
                items: {for (final g in _gelombangList) g.id: g.label},
                onChanged: (v) => setState(() => _gelombangId = v),
              ),
            ],
            const SizedBox(height: 8),
            _section('Data Orang Tua / Wali'),
            _field(_namaOrtuCtrl, 'Nama Orang Tua / Wali', Icons.family_restroom_rounded),
            _field(_telpOrtuCtrl, 'No. HP Orang Tua', Icons.phone_outlined, keyboardType: TextInputType.phone),
            _field(_alamatOrtuCtrl, 'Alamat Orang Tua', Icons.home_outlined, maxLines: 2),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                key: const Key('profil_submit_button'),
                onPressed: (isSaving || _loadingMaster || _masterError != null) ? null : _submit,
                icon: isSaving
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.verified_user_outlined, size: 20),
                label: Text(isSaving ? 'Menyimpan...' : 'Simpan & Konfirmasi Profil',
                    style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  String? _validateEmail(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Email tidak boleh kosong';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Format email tidak valid';
    return null;
  }

  Widget _banner(String? nis) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1D4ED8), _primary]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.assignment_ind_outlined, color: Colors.white, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Lengkapi data profil${nis != null ? ' (NIS $nis)' : ''} dulu sebelum mengajukan tempat PKL dan presensi.',
                style: GoogleFonts.poppins(color: Colors.white, fontSize: 12.5, height: 1.4),
              ),
            ),
          ],
        ),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(title,
            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: _primary)),
      );

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(color: _textMuted, fontSize: 13),
        prefixIcon: Icon(icon, color: _textMuted, size: 20),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          keyboardType: keyboardType,
          style: GoogleFonts.poppins(fontSize: 13.5, color: _textDark),
          decoration: _decoration(label, icon),
          validator: validator ??
              (v) => (v == null || v.trim().isEmpty) ? '$label tidak boleh kosong' : null,
        ),
      );

  Widget _dropdown<T>({
    required String label,
    required IconData icon,
    required T? value,
    required Map<T, String> items,
    required ValueChanged<T?> onChanged,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          decoration: _decoration(label, icon),
          style: GoogleFonts.poppins(fontSize: 13.5, color: _textDark),
          items: items.entries
              .map((e) => DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: onChanged,
          validator: (v) => v == null ? '$label wajib dipilih' : null,
        ),
      );

  Widget _errorBox(String msg) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('Gagal memuat jurusan/gelombang: $msg',
                  style: GoogleFonts.poppins(fontSize: 12, color: const Color(0xFF991B1B))),
            ),
            TextButton(onPressed: _loadMaster, child: const Text('Coba lagi')),
          ],
        ),
      );
}
