class Village {
  const Village({required this.id, required this.name});

  final int id;
  final String name;

  Map<String, dynamic> toJson() => {'id_desa': id, 'nama_desa': name};

  Village copyWith({int? id, String? name}) =>
      Village(id: id ?? this.id, name: name ?? this.name);

  factory Village.fromJson(Map<String, dynamic> json) {
    return Village(
      id: json['id_desa'] is int
          ? json['id_desa'] as int
          : int.tryParse(json['id_desa']?.toString() ?? '') ?? 0,
      name: json['nama_desa']?.toString() ?? '',
    );
  }
}
