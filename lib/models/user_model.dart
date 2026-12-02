class UserModel {
  const UserModel({
    required this.token,
    required this.roles,
    this.name,
    this.email,
    this.phone,
    this.villageName,
    this.villageId,
    this.rt,
    this.rw,
    this.username,
    this.avatarUrl,
    this.accountId,
  });

  final String token;
  final List<String> roles;
  final String? name;
  final String? email;
  final String? phone;
  final String? villageName;
  final String? villageId;
  final String? rt;
  final String? rw;
  final String? username;
  final String? avatarUrl;
  final String? accountId;

  UserModel copyWith({
    String? token,
    List<String>? roles,
    String? name,
    String? email,
    String? phone,
    String? villageName,
    String? villageId,
    String? rt,
    String? rw,
    String? username,
    String? avatarUrl,
    String? accountId,
  }) => UserModel(
    token: token ?? this.token,
    roles: List.unmodifiable(roles ?? this.roles),
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    villageName: villageName ?? this.villageName,
    villageId: villageId ?? this.villageId,
    rt: rt ?? this.rt,
    rw: rw ?? this.rw,
    username: username ?? this.username,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    accountId: accountId ?? this.accountId,
  );

  factory UserModel.fromJson(Map<String, dynamic> json) =>
      UserModel.fromLoginJson(json);

  Map<String, dynamic> toJson() => {
    'token': token,
    'roles': roles,
    'nama_lengkap': name,
    'email': email,
    'no_telepon': phone,
    'nama_desa': villageName,
    'id_desa': villageId,
    'rt': rt,
    'rw': rw,
    'username': username,
    'foto_url': avatarUrl,
  };

  factory UserModel.fromLoginJson(Map<String, dynamic> json) {
    final data = _asMap(json['data']) ?? json;
    final user =
        _asMap(data['user']) ??
        _asMap(json['user']) ??
        _asMap(data['petugas']) ??
        _asMap(json['petugas']) ??
        const <String, dynamic>{};
    final rawToken = _firstNonNull([
      data['token'],
      data['access_token'],
      data['accessToken'],
      data['plainTextToken'],
      json['token'],
      json['access_token'],
      json['accessToken'],
      json['plainTextToken'],
    ]);
    final token = _tokenValue(rawToken);
    final rawRoles = _firstNonNull([
      data['roles'],
      user['roles'],
      json['roles'],
      data['role'],
      user['role'],
      json['role'],
    ]);

    if (token == null) {
      throw const FormatException('Token tidak ditemukan pada respons login.');
    }
    final roles = _roleList(rawRoles);
    if (roles.isEmpty) {
      throw const FormatException(
        'Daftar role tidak valid pada respons login.',
      );
    }

    return UserModel(
      token: token,
      roles: roles,
      name: _stringOrNull(
        user['nama_lengkap'] ?? user['name'] ?? data['name'] ?? json['name'],
      ),
      email: _stringOrNull(user['email'] ?? data['email'] ?? json['email']),
      phone: _stringOrNull(
        user['no_telepon'] ??
            user['no_wa'] ??
            user['no_hp'] ??
            user['phone'] ??
            user['phone_number'] ??
            user['telepon'] ??
            user['nomor_telepon'] ??
            data['phone'] ??
            data['no_hp'] ??
            json['phone'] ??
            json['no_hp'],
      ),
      villageName: _stringOrNull(
        user['nama_desa'] ?? user['desa'] ?? data['nama_desa'] ?? data['desa'],
      ),
      villageId: _idValue(
        user['id_desa'] ??
            user['desa_id'] ??
            data['id_desa'] ??
            data['desa_id'],
      ),
      rt: _stringOrNull(user['rt'] ?? data['rt']),
      rw: _stringOrNull(user['rw'] ?? data['rw']),
      avatarUrl: _stringOrNull(user['foto_url']),
      username: _stringOrNull(
        user['username'] ?? data['username'] ?? json['username'],
      ),
      accountId: _accountId(
        user['id'] ??
            user['account_id'] ??
            user['id_user'] ??
            user['user_id'] ??
            data['id'] ??
            data['account_id'] ??
            data['user_id'] ??
            json['id'] ??
            json['account_id'] ??
            json['user_id'],
      ),
    );
  }

  static Object? _firstNonNull(Iterable<Object?> values) {
    for (final value in values) {
      if (value != null) return value;
    }
    return null;
  }

  static Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  static String? _tokenValue(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    final tokenMap = _asMap(value);
    if (tokenMap == null) return null;
    final nestedToken = _firstNonNull([
      tokenMap['plainTextToken'],
      tokenMap['access_token'],
      tokenMap['accessToken'],
      tokenMap['token'],
    ]);
    if (nestedToken is String && nestedToken.trim().isNotEmpty) {
      return nestedToken.trim();
    }
    return null;
  }

  static List<String> _roleList(Object? value) {
    final values = value is List ? value : [value];
    return values
        .map(_roleName)
        .whereType<String>()
        .expand((role) => role.split(','))
        .map(
          (role) => switch (role.trim().toLowerCase()) {
            'sanitarian' || 'staf_backup_kluster4' => 'petugas',
            'kepala_puskesmas' => 'admin',
            final normalized => normalized,
          },
        )
        .where((role) => role.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  static String? _stringOrNull(Object? value) => value is String ? value : null;

  static String? _idValue(Object? value) {
    if (value == null) return null;
    final id = value.toString().trim();
    return id.isEmpty ? null : id;
  }

  static String? _accountId(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is int && value > 0) return value.toString();
    return null;
  }

  static String? _roleName(Object? value) {
    if (value is String) return value;
    if (value is Map) {
      final name =
          value['name'] ?? value['slug'] ?? value['nama'] ?? value['role'];
      return name is String ? name : null;
    }
    return null;
  }
}
