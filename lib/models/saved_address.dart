class SavedAddress {
  const SavedAddress({
    required this.villageId,
    required this.rt,
    required this.rw,
    required this.detail,
    this.villageName,
  });

  final String villageId;
  final String rt;
  final String rw;
  final String detail;
  final String? villageName;

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    final rawId = json['id_desa'];
    return SavedAddress(
      villageId: (rawId ?? '').toString(),
      rt: json['rt']?.toString() ?? '',
      rw: json['rw']?.toString() ?? '',
      detail: json['alamat_detail']?.toString() ?? '',
      villageName: json['nama_desa']?.toString(),
    );
  }

  SavedAddress copyWith({
    String? villageId,
    String? rt,
    String? rw,
    String? detail,
    String? villageName,
  }) => SavedAddress(
    villageId: villageId ?? this.villageId,
    rt: rt ?? this.rt,
    rw: rw ?? this.rw,
    detail: detail ?? this.detail,
    villageName: villageName ?? this.villageName,
  );

  Map<String, dynamic> toJson() => {
    'id_desa': villageId,
    'rt': rt,
    'rw': rw,
    'alamat_detail': detail,
  };
}
