/// PengajuanModel — Representasi data pengajuan PKL.
///
/// Mendukung respon dari BE Laravel (simakin-api /pengajuan-pkl & /pengajuan):
/// {
///   "id": 1,
///   "perusahaan": { "id": 1, "nama": "PT ..." },
///   "gelombang": { "id": 1, "nama": "Gelombang 1" },
///   "status": "pending" | "approved" | "rejected",
///   ...
/// }
class PengajuanModel {
  final int? id;
  final int? siswaId;
  final int? perusahaanId;
  final int? gelombangId;
  final String namaPerusahaan;
  final String alamat;
  final String bidangUsaha;
  final String namaKontak;
  final String noTelepon;
  final String? catatan;
  final String status; // 'pending' | 'approved' | 'rejected' | 'disetujui' | 'ditolak'
  final String? alasanPenolakan;
  final String? tanggalMulai;
  final String? tanggalSelesai;
  final String? createdAt;
  final String? updatedAt;

  const PengajuanModel({
    this.id,
    this.siswaId,
    this.perusahaanId,
    this.gelombangId,
    required this.namaPerusahaan,
    required this.alamat,
    required this.bidangUsaha,
    required this.namaKontak,
    required this.noTelepon,
    this.catatan,
    this.status = 'pending',
    this.alasanPenolakan,
    this.tanggalMulai,
    this.tanggalSelesai,
    this.createdAt,
    this.updatedAt,
  });

  factory PengajuanModel.fromJson(Map<String, dynamic> json) {
    // Ekstraksi nama perusahaan (bisa string langsung atau objek dari BE Laravel)
    String namaPerusahaan = '';
    if (json['nama_perusahaan'] != null) {
      namaPerusahaan = json['nama_perusahaan'].toString();
    } else if (json['perusahaan'] is Map) {
      namaPerusahaan = (json['perusahaan'] as Map)['nama']?.toString() ?? '';
    }

    int? perusahaanId;
    if (json['perusahaan_id'] != null) {
      perusahaanId = json['perusahaan_id'] as int?;
    } else if (json['perusahaan'] is Map) {
      perusahaanId = (json['perusahaan'] as Map)['id'] as int?;
    }

    int? gelombangId;
    if (json['gelombang_id'] != null) {
      gelombangId = json['gelombang_id'] as int?;
    } else if (json['gelombang'] is Map) {
      gelombangId = (json['gelombang'] as Map)['id'] as int?;
    }

    return PengajuanModel(
      id: json['id'] as int?,
      siswaId: json['siswa_id'] as int?,
      perusahaanId: perusahaanId,
      gelombangId: gelombangId,
      namaPerusahaan: namaPerusahaan,
      alamat: json['alamat'] as String? ?? '',
      bidangUsaha: json['bidang_usaha'] as String? ?? '',
      namaKontak: json['nama_kontak'] as String? ?? '',
      noTelepon: json['no_telepon'] as String? ?? '',
      catatan: json['catatan'] as String?,
      status: json['status'] as String? ?? 'pending',
      alasanPenolakan: json['alasan_penolakan'] as String?,
      tanggalMulai: json['tanggal_mulai'] as String?,
      tanggalSelesai: json['tanggal_selesai'] as String?,
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'nama_perusahaan': namaPerusahaan,
        'alamat': alamat,
        'bidang_usaha': bidangUsaha,
        'nama_kontak': namaKontak,
        'no_telepon': noTelepon,
        if (perusahaanId != null) 'perusahaan_id': perusahaanId,
        if (gelombangId != null) 'gelombang_id': gelombangId,
        if (catatan != null) 'catatan': catatan,
        if (tanggalMulai != null) 'tanggal_mulai': tanggalMulai,
        if (tanggalSelesai != null) 'tanggal_selesai': tanggalSelesai,
      };

  // Status label untuk UI
  String get statusLabel {
    switch (status.toLowerCase()) {
      case 'disetujui':
      case 'approved':
        return 'Disetujui';
      case 'ditolak':
      case 'rejected':
        return 'Ditolak';
      default:
        return 'Menunggu';
    }
  }

  bool get isApproved => status.toLowerCase() == 'disetujui' || status.toLowerCase() == 'approved';
  bool get isRejected => status.toLowerCase() == 'ditolak' || status.toLowerCase() == 'rejected';
  bool get isPending => status.toLowerCase() == 'pending' || status.toLowerCase() == 'menunggu';
}
