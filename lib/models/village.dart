class Village {
  const Village({required this.id, required this.name});

  final String id;
  String get idDesa => id;
  final String name;

  Map<String, dynamic> toJson() => {'id_desa': id, 'nama_desa': name};

  Village copyWith({String? id, String? name}) =>
      Village(id: id ?? this.id, name: name ?? this.name);

  factory Village.fromJson(Map<String, dynamic> json) {
    return Village(
      id: (json['id_desa'] ?? json['id'] ?? '').toString(),
      name: (json['nama_desa'] ?? json['desa'] ?? json['name'] ?? '')
          .toString(),
    );
  }
}
