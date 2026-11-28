import 'package:flutter/foundation.dart';

abstract final class AppConfig {
  static const _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _productionApiBaseUrl = 'https://ottersan.wstif-polije.com/api';

  static String get apiBaseUrl {
    // 1. Prioritas tertinggi: jika diset manual lewat --dart-define
    if (_configuredApiBaseUrl.trim().isNotEmpty) {
      return _configuredApiBaseUrl.trim();
    }

    // 2. Mode Release (APK yang di-build untuk dibagikan) -> otomatis ke Server Hosting
    if (kReleaseMode) {
      return _productionApiBaseUrl;
    }

    // 3. Mode Debug (flutter run dari VS Code) -> otomatis ke Lokal
    if (kIsWeb) {
      final browserUri = Uri.base;
      final host = browserUri.host.isEmpty ? '127.0.0.1' : browserUri.host;
      final scheme = browserUri.scheme == 'https' ? 'https' : 'http';

      return Uri(
        scheme: scheme,
        host: host,
        port: 8000,
        path: '/api',
      ).toString();
    }

    return 'http://127.0.0.1:8000/api';
  }
}
