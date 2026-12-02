import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../constants/app_config.dart';
import '../models/officer_dashboard_data.dart';
import '../models/risk_score.dart';
import '../models/visit_schedule.dart';
import 'api_service.dart';
import 'auth_token_storage.dart';
import 'session_expiry_handler.dart';

/// API petugas untuk dashboard, tugas warga, STBM desa, dan inspeksi IKL.
class OfficerApiService {
  OfficerApiService({http.Client? client, AuthTokenStore? tokenStore})
    : _client = client ?? http.Client(),
      _tokenStore = tokenStore ?? AuthTokenStorage();

  final http.Client _client;
  final AuthTokenStore _tokenStore;
  final Uri _configuredUri = Uri.parse(AppConfig.apiBaseUrl.trim());

  Future<Map<String, dynamic>> loginOfficer({
    required String identifier,
    required String password,
  }) async {
    final response = await _request(
      () => _client.post(
        _legacyEndpoint('petugas/login'),
        headers: _jsonHeaders,
        body: jsonEncode({
          'identifier': identifier.trim(),
          'password': password,
        }),
      ),
    );
    return _decode(response);
  }

  Future<void> logoutOfficer(String token) async {
    final response = await _requestWithFallback(
      () => _client.post(
        _officerEndpoint('logout'),
        headers: _authHeaders(token),
      ),
      () => _client.post(
        _legacyEndpoint('auth/logout'),
        headers: _authHeaders(token),
      ),
    );
    await _decode(response, token: token);
  }

  Future<OfficerDashboardData> getDashboard(String token) async {
    final response = await _requestWithFallback(
      () => _client.get(
        _officerEndpoint('dashboard'),
        headers: _authHeaders(token),
      ),
      () => _client.get(
        _legacyEndpoint('petugas/jadwal'),
        headers: _authHeaders(token),
      ),
    );
    return OfficerDashboardData.fromJson(await _decode(response, token: token));
  }

  Future<List<VisitSchedule>> getTasks(
    String token, {
    String filter = 'semua',
    String search = '',
  }) async {
    final response = await _requestWithFallback(
      () {
        final uri = _officerEndpoint('tasks').replace(
          queryParameters: {
            'filter': filter,
            if (search.trim().isNotEmpty) 'search': search.trim(),
          },
        );
        return _client.get(uri, headers: _authHeaders(token));
      },
      () => _client.get(
        _legacyEndpoint('petugas/jadwal'),
        headers: _authHeaders(token),
      ),
    );
    return _extractSchedules(await _decode(response, token: token));
  }

  Future<List<VisitSchedule>> fetchTasks({
    required String token,
    String filter = 'semua',
    String search = '',
  }) => getTasks(token, filter: filter, search: search);

  /// Alias untuk kompatibilitas dengan pemanggil service sebelumnya.
  Future<List<VisitSchedule>> getMySchedules(String token) => getTasks(token);

  Future<List<StbmDesa>> getStbmDesa(String token) async {
    final response = await _requestWithFallback(
      () => _client.get(
        _officerEndpoint('stbm-desa'),
        headers: _authHeaders(token),
      ),
      () => _client.get(_legacyEndpoint('desa'), headers: _authHeaders(token)),
    );
    final body = await _decode(response, token: token);
    final payload = body['data'] ?? body['desa'];
    if (payload is! List) return const [];
    return payload
        .whereType<Map>()
        .map((row) => StbmDesa.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<void> verifyReport({
    required String token,
    required String reportId,
    String note = '',
  }) async {
    final response = await _requestWithFallback(
      () => _client.post(
        _officerEndpoint('reports/$reportId/verify'),
        headers: _authHeaders(token),
        body: jsonEncode({'catatan_petugas': note}),
      ),
      () => _client.post(
        _legacyEndpoint('petugas/jadwal/$reportId/update'),
        headers: _authHeaders(token),
        body: jsonEncode({
          'status_kunjungan': 'diproses',
          'catatan_petugas': note,
        }),
      ),
    );
    await _decode(response, token: token);
  }

  Future<Map<String, dynamic>> submitInspection({
    required String token,
    required String scheduleId,
    String? reportId,
    String? categoryIkl,
    required String waterSource,
    required int pollutantDistance,
    required List<bool> riskIndicators,
    required String inspectionDate,
    required String intervention,
    required String interventionNote,
    required String recommendation,
    required String officerNote,
    XFile? photo,
    List<String>? indicatorQuestions,
  }) async {
    if (riskIndicators.length == 7) {
      RiskScore.totalDynamic(riskIndicators);
    } else {
      RiskScore.total(riskIndicators);
    }
    final isDynamic = categoryIkl != null;
    final score = isDynamic ? RiskScore.totalDynamic(riskIndicators) : null;
    final riskCategory = isDynamic
        ? RiskScore.dynamicCategory(
            score!,
            urgentWaterFinding: categoryIkl == 'sumur_bor' && riskIndicators[6],
          )
        : null;
    final legacyAnswers = isDynamic
        ? switch (categoryIkl) {
            'sumur_gali' => [
              riskIndicators[2],
              riskIndicators[5],
              riskIndicators[3],
              riskIndicators[4],
              false,
            ],
            'sumur_bor' => [
              riskIndicators[3],
              riskIndicators[5],
              riskIndicators[1],
              riskIndicators[2],
              riskIndicators[6],
            ],
            _ => List<bool>.filled(5, false),
          }
        : riskIndicators;
    final payload = <String, dynamic>{
      'id_jadwal': scheduleId,
      'id_laporan': ?reportId,
      'kategori_ikl': ?categoryIkl,
      'jenis_sarana_air': waterSource,
      'jarak_sumber_pencemar': pollutantDistance,
      'tanggal_inspeksi': inspectionDate,
      if (isDynamic) ...{
        for (var index = 0; index < 7; index++)
          RiskScore.fields[index]: riskIndicators[index] ? 1 : 0,
        'detail_indikator': [
          for (var index = 0; index < 7; index++)
            {
              'nomor': index + 1,
              'pertanyaan':
                  indicatorQuestions != null &&
                      index < indicatorQuestions.length
                  ? indicatorQuestions[index]
                  : RiskScore.questionsFor(categoryIkl)[index],
              'jawaban_ya': riskIndicators[index],
            },
        ],
        'total_skor_ya': score,
        'kategori_risiko': riskCategory,
      },
      for (var index = 0; index < RiskScore.legacyFields.length; index++)
        RiskScore.legacyFields[index]: legacyAnswers[index],
      'intervensi_fisik': intervention,
      'catatan_intervensi': interventionNote,
      'rekomendasi_sanitarian': recommendation,
      'catatan_petugas': officerNote,
    };
    final http.Response response;
    if (photo == null) {
      response = await _request(
        () => _client.post(
          _officerEndpoint('inspections'),
          headers: _authHeaders(token),
          body: jsonEncode(payload),
        ),
      );
    } else {
      final request =
          http.MultipartRequest('POST', _officerEndpoint('inspections'))
            ..headers.addAll({
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            })
            ..fields.addAll({
              for (final entry in payload.entries)
                entry.key: entry.value is bool
                    ? (entry.value == true ? '1' : '0')
                    : entry.value is Map || entry.value is List
                    ? jsonEncode(entry.value)
                    : entry.value.toString(),
            })
            ..files.add(
              http.MultipartFile.fromBytes(
                'foto_bukti',
                await photo.readAsBytes(),
                filename: photo.name,
              ),
            );
      response = await _send(request);
    }
    final body = await _decode(response, token: token);
    final data = body['data'];
    if (data is! Map || data['status_kunjungan'] != 'selesai') {
      throw const ApiOfficerException(
        'Konfirmasi hasil inspeksi tidak lengkap. Segarkan daftar jadwal sebelum mencoba lagi.',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> submitVisitResult({
    required String token,
    required String scheduleId,
    required String status,
    required String officerNote,
    XFile? photo,
  }) async {
    final request =
        http.MultipartRequest(
            'POST',
            _legacyEndpoint('petugas/jadwal/$scheduleId/update'),
          )
          ..headers.addAll(_authHeaders(token))
          ..fields['status_kunjungan'] = status
          ..fields['catatan_petugas'] = officerNote;

    if (photo != null) {
      request.files.add(
        await http.MultipartFile.fromPath('foto_bukti', photo.path),
      );
    }

    await _decode(await _send(request), token: token);
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 20));
      return await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiOfficerException(
        'Server terlalu lama merespons. Coba lagi.',
      );
    } on SocketException {
      throw const ApiOfficerException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiOfficerException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  Future<http.Response> _requestWithFallback(
    Future<http.Response> Function() primary,
    Future<http.Response> Function() fallback,
  ) async {
    final response = await _request(primary);
    if (response.statusCode != 404 && response.statusCode != 405) {
      return response;
    }
    return _request(fallback);
  }

  Future<http.Response> _request(
    Future<http.Response> Function() request,
  ) async {
    try {
      return await request().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiOfficerException(
        'Server terlalu lama merespons. Coba lagi.',
      );
    } on SocketException {
      throw const ApiOfficerException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiOfficerException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  List<VisitSchedule> _extractSchedules(Map<String, dynamic> body) {
    final result = <VisitSchedule>[];
    final seenIds = <String>{};
    void addRows(Object? value) {
      if (value is List) {
        for (final row in value.whereType<Map>()) {
          final map = Map<String, dynamic>.from(row);
          final item = VisitSchedule.fromJson(map);
          final key =
              '${item.isInspection ? 'schedule' : 'report'}:${item.scheduleId ?? item.id}:${item.status}:${item.reporterName}:${item.category}';
          if (!seenIds.add(key)) continue;
          result.add(item);
        }
      }
    }

    addRows(body['tasks']);
    addRows(body['jadwal']);
    addRows(body['schedules']);
    addRows(body['reports']);
    addRows(body['laporan']);
    addRows(body['recent_reports']);
    addRows(body['today_schedules']);

    final data = body['data'];
    if (data is List) {
      addRows(data);
    } else if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      for (final key in const [
        'tasks',
        'items',
        'jadwal',
        'schedules',
        'reports',
        'laporan',
        'recent_reports',
        'recentReports',
        'today_schedules',
        'todaySchedules',
        'data',
      ]) {
        addRows(map[key]);
        final nested = map[key];
        if (nested is Map) {
          final nestedMap = Map<String, dynamic>.from(nested);
          addRows(nestedMap['data']);
          addRows(nestedMap['items']);
          addRows(nestedMap['tasks']);
        }
      }
    }

    for (final key in const [
      'tasks',
      'items',
      'jadwal',
      'schedules',
      'reports',
      'laporan',
      'recent_reports',
      'recentReports',
      'today_schedules',
      'todaySchedules',
    ]) {
      addRows(body[key]);
    }
    return result;
  }

  Uri _officerEndpoint(String path) {
    final configuredPath = _configuredUri.path.replaceFirst(RegExp(r'/+$'), '');
    final apiPath = configuredPath.endsWith('/api/v1')
        ? configuredPath
        : configuredPath.endsWith('/api')
        ? '$configuredPath/v1'
        : '$configuredPath/api/v1';
    return _configuredUri.replace(path: '$apiPath/officer/$path');
  }

  Uri _legacyEndpoint(String path) {
    var basePath = _configuredUri.path.replaceFirst(RegExp(r'/+$'), '');
    if (basePath.endsWith('/api/v1')) {
      basePath = basePath.substring(0, basePath.length - 3);
    }
    return _configuredUri.replace(path: '$basePath/$path');
  }

  static const _jsonHeaders = {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Map<String, String> _authHeaders(String token) => {
    ..._jsonHeaders,
    'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _decode(
    http.Response response, {
    String? token,
  }) async {
    Map<String, dynamic> body;
    if (response.body.trim().isEmpty &&
        response.statusCode >= 200 &&
        response.statusCode < 300) {
      body = const {};
    } else {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is! Map) {
          throw const FormatException('Respons bukan objek JSON.');
        }
        body = Map<String, dynamic>.from(decoded);
      } on FormatException {
        throw ApiOfficerException(
          'Respons server tidak dapat dibaca.',
          statusCode: response.statusCode,
        );
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if ((response.statusCode == 401 || response.statusCode == 419) &&
          token != null &&
          await _tokenStore.getToken() == token) {
        await ApiService.clearSavedSession(tokenStore: _tokenStore);
        SessionExpiryHandler.redirectToLogin();
      }
      final errors = body['errors'];
      final firstError = errors is Map
          ? errors.values
                .whereType<List>()
                .expand((messages) => messages)
                .whereType<String>()
                .firstOrNull
          : null;
      final message = body['message'];
      final serverMessage = firstError ?? (message is String ? message : null);
      throw ApiOfficerException(
        _userFacingErrorMessage(serverMessage, statusCode: response.statusCode),
        statusCode: response.statusCode,
      );
    }

    return body;
  }

  String _userFacingErrorMessage(String? message, {required int statusCode}) {
    if (statusCode == 429) {
      return 'Terlalu banyak percobaan, silakan tunggu 1 menit';
    }
    if (statusCode == 401 || statusCode == 419) {
      return 'Sesi telah berakhir. Silakan masuk kembali.';
    }
    if (message == null || message.trim().isEmpty) {
      return 'Permintaan gagal. Coba lagi.';
    }
    final normalized = message.toLowerCase();
    if (normalized.contains('sqlstate[') ||
        normalized.contains('unknown column')) {
      return 'Data jadwal belum dapat dimuat. Hubungi admin untuk memeriksa konfigurasi server.';
    }
    return message;
  }
}

class ApiOfficerException implements Exception {
  const ApiOfficerException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
