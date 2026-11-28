class SavedAddress {
  const SavedAddress({
    required this.villageId,
    required this.rt,
    required this.rw,
    required this.detail,
    this.villageName,
  });

  final int villageId;
  final String rt;
  final String rw;
  final String detail;
  final String? villageName;

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    final rawId = json['id_desa'];
    return SavedAddress(
      villageId: rawId is int
          ? rawId
          : int.tryParse(rawId?.toString() ?? '') ?? 0,
      rt: json['rt']?.toString() ?? '',
      rw: json['rw']?.toString() ?? '',
      detail: json['alamat_detail']?.toString() ?? '',
      villageName: json['nama_desa']?.toString(),
    );
  }

  SavedAddress copyWith({
    int? villageId,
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
