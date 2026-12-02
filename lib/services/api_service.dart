import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_config.dart';
import '../models/education_article.dart';
import '../models/ticket_status.dart';
import '../models/village.dart';
import 'auth_token_storage.dart';
import 'citizen_report_cache.dart';
import 'profile_service.dart';
import 'session_expiry_handler.dart';
import 'tracking_filter_preferences.dart';

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

typedef CitizenReportPage = ({
  List<TicketStatus> reports,
  int currentPage,
  int lastPage,
});

typedef EducationArticlePage = ({
  List<EducationArticle> articles,
  int currentPage,
  int lastPage,
  int perPage,
  int total,
  bool hasMore,
});

class ApiService {
  ApiService({
    http.Client? client,
    AuthTokenStore? tokenStore,
    CitizenReportCache? reportCache,
  }) : _client = client ?? http.Client(),
       _tokenStore = tokenStore ?? AuthTokenStorage(),
       _reportCache = reportCache ?? CitizenReportCache.instance;

  final http.Client _client;
  final AuthTokenStore _tokenStore;
  final CitizenReportCache _reportCache;
  static const _educationArticlesPerPage = 10;
  static const _roleKey = 'auth_role';
  static const _userNameKey = 'auth_user_name';
  static const _userPhoneKey = 'auth_user_phone';
  static const _userVillageKey = 'auth_user_village';
  static const _userRtKey = 'auth_user_rt';
  static const _userRwKey = 'auth_user_rw';
  static const _rolesKey = 'auth_roles';
  static const _accountIdKey = TrackingFilterPreferences.accountIdKey;
  static const _savedCitizenTicketsKey = 'saved_citizen_tickets';
  static const _ticketCachePrefix = 'citizen_ticket_cache_';
  static const _cachedCitizenTicketStatusesKey =
      'cached_citizen_ticket_statuses';
  final Uri _baseUri = Uri.parse(
    '${AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/$'), '')}/',
  );

  Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final response = await _postLogin(
      'auth/login',
      identifier: identifier,
      password: password,
    );

    if (response.statusCode == 401 || response.statusCode == 404) {
      final officerResponse = await _postLogin(
        'petugas/login',
        identifier: identifier,
        password: password,
      );
      return _saveSession(_decode(officerResponse), fallbackRole: 'petugas');
    }

    return _saveSession(_decode(response), fallbackRole: 'warga');
  }

  Future<Map<String, dynamic>> register({
    required String namaLengkap,
    required String username,
    required String email,
    required String password,
    required String phone,
    required String villageId,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedPhone = phone.replaceAll(RegExp(r'[\s()-]'), '');
    final requestBody = {
      'nama_lengkap': namaLengkap.trim(),
      'username': username.trim(),
      'email': normalizedEmail,
      'password': password,
      'password_confirmation': password,
      'no_telepon': normalizedPhone,
      'no_hp': normalizedPhone,
      'id_desa': villageId,
    };
    final response = await _post(
      _endpoint('auth/register'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(requestBody),
    );
    return _saveSession(
      _decode(response),
      fallbackRole: 'warga',
      fallbackName: namaLengkap,
      fallbackUsername: username,
      fallbackEmail: normalizedEmail,
      fallbackPhone: normalizedPhone,
    );
  }

  Future<http.Response> _postLogin(
    String path, {
    required String identifier,
    required String password,
  }) => _post(
    _endpoint(path),
    headers: {'Accept': 'application/json', 'Content-Type': 'application/json'},
    body: jsonEncode({'identifier': identifier.trim(), 'password': password}),
  );

  Future<http.Response> _get(Uri uri, {Map<String, String>? headers}) async {
    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 8));
      await _invalidateExpiredSession(response, headers?['Authorization']);
      return response;
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on SocketException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  Future<http.Response> _post(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) async {
    try {
      final response = await _client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 8));
      await _invalidateExpiredSession(response, headers?['Authorization']);
      return response;
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on SocketException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  Future<http.StreamedResponse> _send(http.BaseRequest request) async {
    try {
      final response = await _client
          .send(request)
          .timeout(const Duration(seconds: 8));
      await _invalidateExpiredSession(
        http.Response('', response.statusCode),
        request.headers['Authorization'],
      );
      return response;
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on SocketException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  Future<void> _invalidateExpiredSession(
    http.Response response,
    String? authorization,
  ) async {
    if ((response.statusCode != 401 && response.statusCode != 419) ||
        authorization == null ||
        !authorization.startsWith('Bearer ')) {
      return;
    }
    final requestToken = authorization.substring('Bearer '.length);
    if (await _tokenStore.getToken() != requestToken) return;
    try {
      await clearSavedSession(
        tokenStore: _tokenStore,
        reportCache: _reportCache,
      );
      SessionExpiryHandler.redirectToLogin();
    } on AuthTokenStorageException {
      throw const ApiException(
        'Sesi berakhir, tetapi token lokal tidak dapat dihapus.',
      );
    } on Exception catch (error) {
      throw ApiException(
        'Sesi berakhir, tetapi cache lokal gagal dibersihkan: $error',
      );
    }
  }

  Future<Map<String, dynamic>> _saveSession(
    Map<String, dynamic> response, {
    required String fallbackRole,
    String? fallbackName,
    String? fallbackUsername,
    String? fallbackEmail,
    String? fallbackPhone,
  }) async {
    final responseData = _stringKeyedMap(response['data']);
    final tokenValue = response['token'] ?? responseData?['token'];
    final token = tokenValue is String ? tokenValue : null;
    if (token == null || token.isEmpty) {
      throw const ApiException('Token login tidak diterima server.');
    }

    final user = _userFromResponse(response);
    final role = _roleFromResponse(response) ?? fallbackRole;
    final userName =
        _firstNonEmptyString([user['nama_lengkap'], user['name']]) ??
        fallbackName?.trim() ??
        '';
    final accountId = _firstNonEmptyString([
      user['id'],
      user['account_id'],
      user['id_user'],
      user['user_id'],
      responseData?['id'],
      responseData?['account_id'],
      responseData?['user_id'],
      response['user_id'],
      response['id'],
      response['account_id'],
    ]);
    await clearSavedSession(
      tokenStore: _tokenStore,
      reportCache: _reportCache,
      preserveAccountId: accountId,
    );
    await _tokenStore.saveToken(token);
    final preferences = await SharedPreferences.getInstance();
    final roleSaved = await preferences.setString(_roleKey, role);
    final accountIdSaved = accountId == null
        ? await preferences.remove(_accountIdKey)
        : await preferences.setString(_accountIdKey, accountId);
    await preferences.setString(
      _userPhoneKey,
      _firstNonEmptyString([
            user['no_telepon'],
            user['no_wa'],
            user['no_hp'],
            user['phone'],
            user['phone_number'],
            user['nomor_telepon'],
          ]) ??
          fallbackPhone?.trim() ??
          '',
    );
    final villageValue = user['nama_desa'] ?? user['desa'];
    await preferences.setString(
      _userVillageKey,
      villageValue?.toString() ?? '',
    );
    await preferences.setString(_userRtKey, user['rt']?.toString() ?? '');
    await preferences.setString(_userRwKey, user['rw']?.toString() ?? '');
    final profileSaved = await ProfileService.replaceForSession(
      preferences,
      name: userName,
      avatarUrl: _firstNonEmptyString([user['foto_url']]),
      email: _firstNonEmptyString([user['email']]) ?? fallbackEmail?.trim(),
      phone:
          _firstNonEmptyString([
            user['no_telepon'],
            user['phone'],
            user['phone_number'],
            user['no_hp'],
            user['nomor_telepon'],
          ]) ??
          fallbackPhone?.trim(),
      username:
          _firstNonEmptyString([user['username']]) ?? fallbackUsername?.trim(),
    );
    if (!roleSaved || !accountIdSaved || !profileSaved) {
      await clearSavedSession(tokenStore: _tokenStore);
      throw const ApiException(
        'Sesi login tidak dapat disimpan pada perangkat.',
      );
    }

    return {...response, 'token': token, 'role': role};
  }

  String? _firstNonEmptyString(Iterable<Object?> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is int && value > 0) return value.toString();
    }
    return null;
  }

  Future<AuthSession?> loadSavedSession() async {
    final preferences = await SharedPreferences.getInstance();
    await clearLegacyCitizenReportData(preferences);
    final token = await _tokenStore.getToken();
    if (token == null || token.isEmpty) return null;

    return AuthSession(
      token: token,
      role: preferences.getString(_roleKey) ?? 'warga',
      userName: preferences.getString(_userNameKey) ?? '',
      phone: preferences.getString(_userPhoneKey),
      villageName: preferences.getString(_userVillageKey),
      rt: preferences.getString(_userRtKey),
      rw: preferences.getString(_userRwKey),
      accountId: preferences.getString(_accountIdKey),
    );
  }

  static Future<void> clearSavedSession({
    AuthTokenStore? tokenStore,
    CitizenReportCache? reportCache,
    String? preserveAccountId,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final oldAccountId = preferences.getString(_accountIdKey);
    if (oldAccountId != null &&
        oldAccountId.isNotEmpty &&
        oldAccountId != preserveAccountId) {
      await (reportCache ?? CitizenReportCache.instance).clearAccount(
        oldAccountId,
      );
    }
    await (tokenStore ?? AuthTokenStorage()).clearAuthentication();
    await preferences.remove(_roleKey);
    await ProfileService.clearForSession(preferences);
    await preferences.remove(_rolesKey);
    await preferences.remove(_accountIdKey);
    await clearLegacyCitizenReportData(preferences);
    await preferences.remove(_userPhoneKey);
    await preferences.remove(_userVillageKey);
    await preferences.remove(_userRtKey);
    await preferences.remove(_userRwKey);
  }

  static bool isOfficerRole(String? role) {
    return (role ?? '')
        .split(',')
        .any(
          (value) => const {
            'petugas',
            'sanitarian',
            'staf_backup_kluster4',
            'admin',
            'kepala_puskesmas',
          }.contains(value.trim().toLowerCase()),
        );
  }

  Map<String, dynamic> _userFromResponse(Map<String, dynamic> response) {
    final user = _stringKeyedMap(response['user']);
    if (user != null) return user;

    final data = _stringKeyedMap(response['data']);
    if (data != null) {
      final nestedUser = _stringKeyedMap(data['user']);
      if (nestedUser != null) return nestedUser;
      return data;
    }
    return const {};
  }

  Map<String, dynamic>? _stringKeyedMap(Object? value) =>
      value is Map ? _mapWithStringKeys(value) : null;

  Map<String, dynamic> _mapWithStringKeys(Map value) => {
    for (final entry in value.entries) entry.key.toString(): entry.value,
  };

  String? _roleFromResponse(Map<String, dynamic> response) {
    final user = _userFromResponse(response);
    final data = _stringKeyedMap(response['data']);
    final role =
        response['role'] ??
        response['level'] ??
        user['role'] ??
        user['level'] ??
        data?['role'] ??
        data?['level'];
    return role is String && role.trim().isNotEmpty
        ? role.trim().toLowerCase()
        : null;
  }

  Future<void> logout(String token) async {
    final response = await _post(
      _endpoint('auth/logout'),
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    );
    _decode(response);
  }

  Future<List<EducationArticle>> getArticles() async {
    final result = await getArticlePage();
    return result.articles;
  }

  Future<EducationArticlePage> getArticlePage({int page = 1}) async {
    final response = await _get(
      _endpoint('v1/educations').replace(
        queryParameters: {
          'page': '$page',
          'per_page': '$_educationArticlesPerPage',
        },
      ),
      headers: {'Accept': 'application/json'},
    );
    final body = _decode(response);
    final data = body['data'];
    final nestedData = data is Map ? data['data'] : data;
    final rows = nestedData is List ? nestedData : const <dynamic>[];
    final articles = rows
        .whereType<Map>()
        .map(
          (row) => EducationArticle.fromJson(_mapWithStringKeys(row), _baseUri),
        )
        .toList();
    final bodyMeta = body['meta'];
    final dataMeta = data is Map ? data['meta'] : null;
    final meta = bodyMeta is Map
        ? bodyMeta
        : dataMeta is Map
        ? dataMeta
        : data is Map
        ? data
        : null;
    final bodyLinks = body['links'];
    final dataLinks = data is Map ? data['links'] : null;
    final links = bodyLinks is Map
        ? bodyLinks
        : dataLinks is Map
        ? dataLinks
        : null;
    final currentPage =
        _paginationInt(meta?['current_page']) ??
        _paginationInt(body['current_page']) ??
        page;
    final total =
        _paginationInt(meta?['total']) ?? _paginationInt(body['total']) ?? 0;
    final serverPerPage =
        _paginationInt(meta?['per_page']) ?? _paginationInt(body['per_page']);
    final perPage = serverPerPage != null && serverPerPage > 0
        ? serverPerPage
        : _educationArticlesPerPage;
    final serverHasMore =
        _paginationBool(meta?['has_more']) ?? _paginationBool(body['has_more']);
    final lastPage =
        _paginationInt(meta?['last_page']) ??
        _paginationInt(body['last_page']) ??
        (total > 0
            ? (total + perPage - 1) ~/ perPage
            : serverHasMore == true || links?['next'] != null || rows.isNotEmpty
            ? currentPage + 1
            : currentPage);
    final hasMore =
        serverHasMore ?? (links?['next'] != null || currentPage < lastPage);

    return (
      articles: articles,
      currentPage: currentPage,
      lastPage: lastPage < currentPage ? currentPage : lastPage,
      perPage: perPage,
      total: total,
      hasMore: hasMore,
    );
  }

  Future<List<Village>> getVillages() async {
    final response = await _get(
      _endpoint('desa'),
      headers: {'Accept': 'application/json'},
    );
    final body = _decode(response);
    final data = body['data'];
    final payload = data is Map
        ? data['data'] ?? data['desa']
        : data ?? body['desa'];
    final rows = payload is List ? payload : const <dynamic>[];

    return rows
        .whereType<Map>()
        .map((row) => Village.fromJson(Map<String, dynamic>.from(row)))
        .where(
          (village) =>
              village.id.trim().isNotEmpty && village.name.trim().isNotEmpty,
        )
        .toList();
  }

  Future<String> submitReport(
    Map<String, dynamic> reportData, {
    XFile? imageFile,
  }) async {
    final token = (await _tokenStore.getToken())?.trim();
    final request = http.MultipartRequest('POST', _endpoint('laporan'))
      ..headers['Accept'] = 'application/json'
      ..fields.addAll({
        for (final entry in reportData.entries)
          if (entry.key != 'nik' && entry.key != 'nik_pelapor')
            entry.key: entry.value?.toString() ?? '',
      });

    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    if (imageFile != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'foto_bukti',
          await imageFile.readAsBytes(),
          filename: imageFile.name,
        ),
      );
    }

    final streamedResponse = await _send(request);
    late final http.Response response;
    try {
      response = await http.Response.fromStream(streamedResponse)
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on SocketException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
    final body = _decode(response);
    final ticketCode = body['kode_tiket'];
    if (ticketCode is! String || ticketCode.trim().isEmpty) {
      throw ApiException(
        'Kode tiket tidak diterima dari server.',
        statusCode: response.statusCode,
      );
    }
    final normalizedTicketCode = ticketCode.trim();
    return normalizedTicketCode;
  }

  Future<TicketStatus> getTicket(String code) async {
    final response = await _get(
      _endpoint('laporan/${Uri.encodeComponent(code)}'),
      headers: {'Accept': 'application/json'},
    );
    final body = _decode(response);
    final ticketData = _stringKeyedMap(body['data']);
    if (ticketData == null) {
      throw ApiException(
        'Format detail laporan dari server tidak valid.',
        statusCode: response.statusCode,
      );
    }
    final responseCode = ticketData['kode_tiket'];
    final ticket = TicketStatus.fromJson({
      ...ticketData,
      'kode_tiket': responseCode is String && responseCode.trim().isNotEmpty
          ? responseCode
          : code,
    });
    try {
      final accountId = await _currentAccountId();
      if (accountId != null) {
        await _reportCache.saveDetail(accountId: accountId, report: ticket);
      }
    } on Exception catch (error) {
      debugPrint('Detail laporan tidak dapat disimpan ke cache lokal: $error');
    }
    return ticket;
  }

  Future<CachedCitizenReportDetail?> getCachedTicketDetail({
    required String? accountId,
    required String code,
  }) async {
    if (accountId == null || accountId.trim().isEmpty) {
      return null;
    }
    if (await _currentAccountId() != accountId) return null;
    return _reportCache.readDetail(accountId: accountId, code: code);
  }

  Future<CachedCitizenReportPage?> getCachedCitizenReportsPage({
    required String? accountId,
    required int page,
    int perPage = 10,
    String? status,
    String? startDate,
    String? endDate,
  }) async {
    if (accountId == null || accountId.trim().isEmpty) {
      return null;
    }
    if (await _currentAccountId() != accountId) return null;
    return _reportCache.readPage(
      accountId: accountId,
      page: page,
      perPage: perPage,
      status: status,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<CitizenReportPage> getCitizenReportsPage({
    required int page,
    int perPage = 10,
    String? status,
    String? startDate,
    String? endDate,
  }) async {
    if (page < 1 || perPage < 1) {
      throw const ApiException('Halaman laporan tidak valid.');
    }

    final token = (await _tokenStore.getToken())?.trim();
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Sesi pengguna tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final uri = _endpoint('v1/laporan/history').replace(
      queryParameters: {
        'page': '$page',
        'per_page': '$perPage',
        if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
        if (startDate != null && startDate.isNotEmpty) 'start_date': startDate,
        if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
      },
    );
    final response = await _get(
      uri,
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    );
    final body = _decode(response);
    final payload = body['data'];
    final nestedPayload = payload is Map ? payload : null;
    final nestedRows = nestedPayload?['data'];
    final rows = payload is List
        ? payload
        : nestedRows is List
        ? nestedRows
        : null;
    if (rows == null) {
      throw ApiException(
        'Format daftar laporan dari server tidak valid.',
        statusCode: response.statusCode,
      );
    }

    final reports = <TicketStatus>[];
    for (final row in rows) {
      if (row is! Map) {
        throw ApiException(
          'Data laporan dari server tidak valid.',
          statusCode: response.statusCode,
        );
      }
      final report = TicketStatus.fromJson(_mapWithStringKeys(row));
      if (report.code.trim().isNotEmpty) reports.add(report);
    }

    final bodyMeta = body['meta'];
    final nestedMeta = nestedPayload?['meta'];
    final meta = bodyMeta is Map
        ? bodyMeta
        : nestedMeta is Map
        ? nestedMeta
        : nestedPayload;
    final bodyLinks = body['links'];
    final nestedLinks = nestedPayload?['links'];
    final links = bodyLinks is Map
        ? bodyLinks
        : nestedLinks is Map
        ? nestedLinks
        : null;
    final currentPage =
        _paginationInt(meta?['current_page']) ??
        _paginationInt(body['current_page']) ??
        page;
    final lastPage =
        _paginationInt(meta?['last_page']) ??
        _paginationInt(body['last_page']) ??
        (links?['next'] != null || rows.length >= perPage
            ? currentPage + 1
            : currentPage);

    final result = (
      reports: reports,
      currentPage: currentPage,
      lastPage: lastPage < currentPage ? currentPage : lastPage,
    );
    try {
      final accountId = await _currentAccountId();
      if (accountId != null) {
        await _reportCache.savePage(
          accountId: accountId,
          page: page,
          perPage: perPage,
          status: status,
          startDate: startDate,
          endDate: endDate,
          currentPage: result.currentPage,
          lastPage: result.lastPage,
          reports: result.reports,
        );
      }
    } on Exception catch (error) {
      debugPrint('Halaman laporan tidak dapat disimpan ke cache lokal: $error');
    }
    return result;
  }

  Future<String?> _currentAccountId() async {
    final token = (await _tokenStore.getToken())?.trim();
    if (token == null || token.isEmpty) return null;
    final preferences = await SharedPreferences.getInstance();
    final accountId = preferences.getString(_accountIdKey)?.trim();
    return accountId == null || accountId.isEmpty ? null : accountId;
  }

  int? _paginationInt(Object? value) {
    if (value is int) return value;
    return value is String ? int.tryParse(value) : null;
  }

  bool? _paginationBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is! String) return null;
    switch (value.trim().toLowerCase()) {
      case 'true':
      case '1':
      case 'yes':
        return true;
      case 'false':
      case '0':
      case 'no':
        return false;
      default:
        return null;
    }
  }

  static Future<void> clearLegacyCitizenReportData(
    SharedPreferences preferences,
  ) async {
    final legacyKeys = preferences
        .getKeys()
        .where(
          (key) =>
              key == _savedCitizenTicketsKey ||
              key == _cachedCitizenTicketStatusesKey ||
              key.startsWith(_ticketCachePrefix),
        )
        .toList(growable: false);
    for (final key in legacyKeys) {
      if (!await preferences.remove(key)) {
        throw const ApiException(
          'Data laporan lokal lama tidak dapat dihapus.',
        );
      }
    }
  }

  Uri _endpoint(String path) => _baseUri.resolve(path);

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('Respons bukan objek JSON.');
      }
      final body = _mapWithStringKeys(decoded);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final fieldErrors = <String, String>{};
        final rawErrors = body['errors'];
        if (rawErrors is Map) {
          for (final entry in rawErrors.entries) {
            final rawMessages = entry.value;
            final message = rawMessages is Iterable
                ? rawMessages
                      .map((value) => value?.toString().trim() ?? '')
                      .firstWhere((value) => value.isNotEmpty, orElse: () => '')
                : rawMessages?.toString().trim() ?? '';
            if (message.isNotEmpty) {
              fieldErrors[entry.key.toString()] = message;
            }
          }
        }
        final rawResponseMessage = body['message'];
        final responseMessage = rawResponseMessage?.toString();
        throw ApiException(
          response.statusCode == 429
              ? 'Terlalu banyak percobaan, silakan tunggu 1 menit'
              : response.statusCode == 401 || response.statusCode == 419
              ? 'Sesi telah berakhir. Silakan masuk kembali.'
              : fieldErrors.values.firstOrNull ??
                    (responseMessage != null && responseMessage.isNotEmpty
                        ? responseMessage
                        : null) ??
                    'Permintaan gagal. Coba lagi.',
          statusCode: response.statusCode,
          fieldErrors: Map.unmodifiable(fieldErrors),
        );
      }

      return body;
    } on FormatException {
      throw ApiException(
        'Respons server tidak dapat dibaca.',
        statusCode: response.statusCode,
      );
    }
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.role,
    required this.userName,
    this.phone,
    this.villageName,
    this.rt,
    this.rw,
    this.accountId,
  });

  final String token;
  final String role;
  final String userName;
  final String? phone;
  final String? villageName;
  final String? rt;
  final String? rw;
  final String? accountId;
}
