import 'report_category.dart';

/// Model data untuk satu jadwal kunjungan petugas ke lapangan.
/// Field-field ini sesuai dengan struktur respons API Laravel.
class VisitSchedule {
  const VisitSchedule({
    required this.id,
    this.scheduleId,
    required this.reporterName,
    required this.address,
    required this.village,
    required this.visitDate,
    required this.status,
    required this.category,
    this.categoryCode,
    required this.description,
    required this.rt,
    required this.rw,
    this.ticketCode = '',
    this.officerNote = '',
    this.photoUrl,
    this.isInspection = false,
    this.riskCategory,
    this.inspectionDate,
    this.intervention,
    this.alamatDetail = '',
    this.latitude,
    this.longitude,
    this.mapsUrl,
    this.reporterPhone = '',
  });

  final int id;
  final int? scheduleId;
  final String reporterName;
  final String address;
  final String village;
  final String visitDate;

  /// Status tiket: 'pending', 'diproses', 'selesai'
  final String status;
  final String category;
  final String? categoryCode;
  final String description;
  final String rt;
  final String rw;
  final String ticketCode;
  final String officerNote;
  final String? photoUrl;
  final bool isInspection;
  final String? riskCategory;
  final String? inspectionDate;
  final String? intervention;
  final String alamatDetail;
  final double? latitude;
  final double? longitude;
  final String? mapsUrl;
  final String reporterPhone;

  bool get hasCoordinates => latitude != null && longitude != null;

  Map<String, dynamic> toJson() => {
    'id_laporan': id,
    'id_jadwal': scheduleId,
    'nama_pelapor': reporterName,
    'alamat': address,
    'nama_desa': village,
    'tanggal_kunjungan': visitDate,
    'status_kunjungan': status,
    'kategori_laporan': categoryCode ?? category,
    'deskripsi': description,
    'rt': rt,
    'rw': rw,
    'kode_tiket': ticketCode,
    'catatan_petugas': officerNote,
    'foto_bukti': photoUrl,
    'is_inspection': isInspection,
    'kategori_risiko': riskCategory,
    'tanggal_inspeksi': inspectionDate,
    'intervensi_fisik': intervention,
    'alamat_detail': alamatDetail,
    'latitude': latitude,
    'longitude': longitude,
    'maps_url': mapsUrl,
    'no_telepon': reporterPhone,
  };

  String get googleMapsNavigationUrl {
    if (hasCoordinates) {
      return 'https://www.google.com/maps/dir/?api=1&destination=${latitude!.toStringAsFixed(6)},${longitude!.toStringAsFixed(6)}&travelmode=driving';
    }

    final villageName = village.replaceFirst(
      RegExp(r'^(desa|kelurahan)\s+', caseSensitive: false),
      '',
    );
    final query =
        'Desa $villageName RT $rt RW $rw '
        '${alamatDetail.trim().isNotEmpty ? alamatDetail.trim() : address.trim()} '
        'Sumbersari Jember';
    return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}';
  }

  /// Parsing dari respons JSON API Laravel
  factory VisitSchedule.fromJson(Map<String, dynamic> json) {
    final scheduleValue = json['jadwal'] ?? json['schedule'];
    final schedule = scheduleValue is Map
        ? Map<String, dynamic>.from(scheduleValue)
        : null;
    final location = json['lokasi'] is Map
        ? Map<String, dynamic>.from(json['lokasi'] as Map)
        : const <String, dynamic>{};
    final villageValue = json['desa'] is Map
        ? json['desa']
        : json['village'] is Map
        ? json['village']
        : json['lokasi'] is Map
        ? ((json['lokasi'] as Map)['desa'] is Map
              ? (json['lokasi'] as Map)['desa']
              : null)
        : null;
    final villageMap = villageValue is Map
        ? Map<String, dynamic>.from(villageValue)
        : const <String, dynamic>{};
    final reporterValue = json['pelapor'] is Map
        ? json['pelapor']
        : json['user'] is Map
        ? json['user']
        : json['warga'] is Map
        ? json['warga']
        : null;
    final reporterMap = reporterValue is Map
        ? Map<String, dynamic>.from(reporterValue)
        : const <String, dynamic>{};
    final inspectionValue =
        json['hasil_inspeksi'] ??
        json['inspection'] ??
        json['hasil_ikl'] ??
        schedule?['hasil_inspeksi'];
    final inspection = inspectionValue is Map
        ? Map<String, dynamic>.from(inspectionValue)
        : const <String, dynamic>{};
    final reportValue =
        json['laporan'] ?? json['report'] ?? json['aduan'] ?? json['data'];
    final report = reportValue is Map
        ? Map<String, dynamic>.from(reportValue)
        : const <String, dynamic>{};
    final desaValue =
        json['desa'] ??
        json['village_name'] ??
        report['desa'] ??
        report['village'];
    final desaMap = desaValue is Map
        ? Map<String, dynamic>.from(desaValue)
        : const <String, dynamic>{};
    final nestedLocation = _map(report['lokasi']) ?? location;
    final nestedPelapor = _map(report['pelapor']) ?? reporterMap;
    final alamatDetail = _stringValue(
      json['alamat_detail'] ??
          json['patokan_alamat'] ??
          report['alamat_detail'] ??
          report['patokan_alamat'] ??
          nestedLocation['alamat_detail'] ??
          nestedLocation['patokan_alamat'] ??
          '',
      fallback: '',
    );
    final id =
        json['id_laporan'] ??
        json['laporan_id'] ??
        report['id_laporan'] ??
        report['id'] ??
        json['id'] ??
        json['id_jadwal'] ??
        schedule?['id_laporan'] ??
        schedule?['id'];
    final type =
        (json['tipe'] ??
                json['type'] ??
                json['jenis'] ??
                json['task_type'] ??
                '')
            .toString()
            .toLowerCase();
    final scheduleId =
        json['id_jadwal'] ??
        json['jadwal_id'] ??
        schedule?['id_jadwal'] ??
        schedule?['id'] ??
        (type.contains('ikl') || type.contains('inspeksi') ? id : null);
    final isInspectionValue =
        type.contains('ikl') ||
        type.contains('inspeksi') ||
        json['is_inspection'] == true ||
        json['id_jadwal'] != null ||
        json['jadwal_id'] != null ||
        schedule != null ||
        inspectionValue != null ||
        json['tanggal_kunjungan'] != null ||
        json['visit_date'] != null;
    final statusValue =
        json['status_kunjungan'] ??
        schedule?['status_kunjungan'] ??
        json['status_verifikasi'] ??
        report['status_verifikasi'] ??
        json['status_laporan'] ??
        report['status_laporan'] ??
        json['status'] ??
        schedule?['status'];
    final reporterName =
        json['nama_pelapor'] ??
        json['citizen_name'] ??
        json['pelapor'] ??
        reporterMap['nama_lengkap'] ??
        reporterMap['name'] ??
        reporterMap['nama'] ??
        nestedPelapor['nama_lengkap'] ??
        nestedPelapor['name'] ??
        nestedPelapor['nama'] ??
        report['nama_pelapor'];
    final ticketCode =
        json['kode_tiket'] ??
        json['ticket_code'] ??
        report['kode_tiket'] ??
        report['ticket_code'];
    final category =
        json['kategori_label'] ??
        json['kategori_laporan'] ??
        json['category'] ??
        json['kategori'] ??
        report['kategori_label'] ??
        report['kategori_laporan'];
    final villageName =
        json['nama_desa'] ??
        desaMap['nama_desa'] ??
        report['nama_desa'] ??
        _map(report['desa'])?['nama_desa'] ??
        json['village_name'] ??
        villageMap['nama_desa'] ??
        villageMap['name'] ??
        (desaValue is String ? desaValue : null) ??
        location['nama_desa'] ??
        location['desa'];
    return VisitSchedule(
      scheduleId: scheduleId is int
          ? scheduleId
          : int.tryParse(scheduleId?.toString() ?? ''),
      id: id is int ? id : int.tryParse(id?.toString() ?? '') ?? 0,
      reporterName: _stringValue(reporterName, fallback: 'Warga Pelapor'),
      address: _stringValue(
        alamatDetail.isNotEmpty
            ? alamatDetail
            : json['alamat'] ?? json['address'] ?? report['alamat'] ?? '',
        fallback: '',
      ),
      alamatDetail: alamatDetail,
      latitude: _toDouble(
        json['latitude'] ?? report['latitude'] ?? nestedLocation['latitude'],
      ),
      longitude: _toDouble(
        json['longitude'] ?? report['longitude'] ?? nestedLocation['longitude'],
      ),
      mapsUrl: _optionalString(
        json['maps_url'] ??
            json['mapsUrl'] ??
            json['google_maps_url'] ??
            report['maps_url'] ??
            report['google_maps_url'],
      ),
      reporterPhone: _stringValue(
        json['no_wa'] ??
            json['no_hp'] ??
            json['no_telepon'] ??
            json['phone'] ??
            json['phone_number'] ??
            reporterMap['no_wa'] ??
            reporterMap['no_hp'] ??
            reporterMap['no_telepon'] ??
            reporterMap['phone'] ??
            reporterMap['phone_number'] ??
            nestedPelapor['no_wa'] ??
            nestedPelapor['no_hp'] ??
            nestedPelapor['no_telepon'] ??
            nestedPelapor['phone'] ??
            nestedPelapor['phone_number'] ??
            report['no_wa'] ??
            report['no_hp'] ??
            report['no_telepon'] ??
            '',
        fallback: '',
      ),
      village: _stringValue(villageName, fallback: '-'),
      visitDate: _stringValue(
        schedule?['tanggal_kunjungan'] ??
            json['tanggal_kunjungan'] ??
            json['visit_date'] ??
            json['created_at'] ??
            report['tanggal_kunjungan'] ??
            report['created_at'],
        fallback: '',
      ),
      status: _stringValue(statusValue, fallback: 'menunggu'),
      category: _normalizeCategory(category),
      categoryCode: category?.toString(),
      description: _stringValue(
        json['deskripsi'] ??
            json['description'] ??
            json['isi_laporan'] ??
            report['deskripsi'] ??
            report['description'] ??
            '',
        fallback: '',
      ),
      rt: _stringValue(
        json['rt'] ??
            report['rt'] ??
            nestedLocation['rt'] ??
            location['rt'] ??
            villageMap['rt'],
      ),
      rw: _stringValue(
        json['rw'] ??
            report['rw'] ??
            nestedLocation['rw'] ??
            location['rw'] ??
            villageMap['rw'],
      ),
      ticketCode: _stringValue(ticketCode, fallback: '-'),
      officerNote: _stringValue(
        schedule?['catatan_petugas'] ?? json['catatan_petugas'],
      ),
      photoUrl: json['foto_bukti'] is String
          ? json['foto_bukti'] as String
          : schedule?['foto_bukti'] is String
          ? schedule!['foto_bukti'] as String
          : null,
      isInspection: isInspectionValue,
      riskCategory: _optionalString(
        inspection['kategori_risiko'] ??
            inspection['kategori_risiko_air'] ??
            json['kategori_risiko'] ??
            json['kategori_risiko_air'],
      ),
      inspectionDate: _optionalString(
        inspection['tanggal_inspeksi'] ??
            json['tanggal_inspeksi'] ??
            schedule?['tanggal_inspeksi'],
      ),
      intervention: _optionalString(
        inspection['intervensi_fisik'] ??
            inspection['jenis_intervensi'] ??
            inspection['catatan_intervensi'] ??
            json['intervensi_fisik'] ??
            json['jenis_intervensi'] ??
            json['catatan_intervensi'] ??
            schedule?['intervensi_fisik'],
      ),
    );
  }

  /// Salin objek dengan nilai yang diperbarui (immutable update)
  VisitSchedule copyWith({
    int? id,
    int? scheduleId,
    String? reporterName,
    String? address,
    String? village,
    String? visitDate,
    String? status,
    String? category,
    String? categoryCode,
    String? description,
    String? rt,
    String? rw,
    String? ticketCode,
    String? officerNote,
    String? photoUrl,
    bool? isInspection,
    String? riskCategory,
    String? inspectionDate,
    String? intervention,
    String? alamatDetail,
    double? latitude,
    double? longitude,
    String? mapsUrl,
    String? reporterPhone,
  }) {
    return VisitSchedule(
      id: id ?? this.id,
      scheduleId: scheduleId ?? this.scheduleId,
      reporterName: reporterName ?? this.reporterName,
      address: address ?? this.address,
      village: village ?? this.village,
      visitDate: visitDate ?? this.visitDate,
      status: status ?? this.status,
      category: category ?? this.category,
      categoryCode: categoryCode ?? this.categoryCode,
      description: description ?? this.description,
      rt: rt ?? this.rt,
      rw: rw ?? this.rw,
      ticketCode: ticketCode ?? this.ticketCode,
      officerNote: officerNote ?? this.officerNote,
      photoUrl: photoUrl ?? this.photoUrl,
      isInspection: isInspection ?? this.isInspection,
      riskCategory: riskCategory ?? this.riskCategory,
      inspectionDate: inspectionDate ?? this.inspectionDate,
      intervention: intervention ?? this.intervention,
      alamatDetail: alamatDetail ?? this.alamatDetail,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      mapsUrl: mapsUrl ?? this.mapsUrl,
      reporterPhone: reporterPhone ?? this.reporterPhone,
    );
  }
}

String _stringValue(Object? value, {String fallback = '-'}) =>
    value is String && value.trim().isNotEmpty ? value.trim() : fallback;

String? _optionalString(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

double? _toDouble(Object? value) {
  final parsed = value is num
      ? value.toDouble()
      : double.tryParse(value?.toString().trim() ?? '');
  return parsed != null && parsed.isFinite ? parsed : null;
}

Map<String, dynamic>? _map(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

String _normalizeCategory(Object? value) {
  return ReportCategory.label(value?.toString(), fallback: 'Masalah Sanitasi');
}

/// Data dummy untuk preview UI sebelum API dihubungkan.
final List<VisitSchedule> dummyVisitSchedules = [
  const VisitSchedule(
    id: 1,
    reporterName: 'Budi Santoso',
    address: 'Jl. Melati No. 12',
    village: 'Desa Sukamaju',
    visitDate: '2026-10-18',
    status: 'pending',
    category: 'Sanitasi Air',
    description: 'Sumber air sumur warga berwarna keruh dan berbau tidak sedap sejak 2 minggu lalu.',
    rt: '03',
    rw: '01',
    ticketCode: 'TKT-001',
  ),
  const VisitSchedule(
    id: 2,
    reporterName: 'Siti Rahayu',
    address: 'Jl. Dahlia No. 5',
    village: 'Desa Cikaret',
    visitDate: '2026-10-19',
    status: 'diproses',
    category: 'Pembuangan Limbah',
    description: 'Limbah rumah tangga mengenang di depan rumah dan menimbulkan bau busuk.',
    rt: '01',
    rw: '02',
    ticketCode: 'TKT-002',
  ),
  const VisitSchedule(
    id: 3,
    reporterName: 'Ahmad Fauzi',
    address: 'Jl. Anggrek No. 8',
    village: 'Desa Bojong',
    visitDate: '2026-10-15',
    status: 'selesai',
    category: 'Jamban / MCK',
    description: 'Fasilitas MCK umum rusak dan tidak dapat digunakan warga.',
    rt: '05',
    rw: '03',
    ticketCode: 'TKT-003',
    officerNote: 'Telah dilakukan perbaikan ringan. Disarankan pengajuan anggaran perbaikan besar ke desa.',
  ),
  const VisitSchedule(
    id: 4,
    reporterName: 'Dewi Lestari',
    address: 'Jl. Kenanga No. 22',
    village: 'Desa Sukamaju',
    visitDate: '2026-10-20',
    status: 'pending',
    category: 'Vektor dan Binatang',
    description:
        'Terdapat sarang nyamuk di sekitar got warga yang jarang dibersihkan.',
    rt: '02',
    rw: '04',
    ticketCode: 'TKT-004',
  ),
  const VisitSchedule(
    id: 5,
    reporterName: 'Hendra Gunawan',
    address: 'Jl. Mawar No. 3',
    village: 'Desa Cikaret',
    visitDate: '2026-10-12',
    status: 'selesai',
    category: 'Sanitasi Air',
    description: 'Pipa air bocor menyebabkan genangan di jalan kampung.',
    rt: '04',
    rw: '02',
    ticketCode: 'TKT-005',
    officerNote: 'Pipa telah diperbaiki oleh PDAM setempat atas koordinasi petugas puskesmas.',
  ),
];
