import 'package:flutter/foundation.dart';

abstract final class AppConfig {
  static const _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _productionApiBaseUrl = 'https://ottersan.wstif-polije.com/api';

  static String get apiBaseUrl {
    // 1. Prioritas tertinggi: jika diset manual lewat --dart-define
    if (_configuredApiBaseUrl.trim().isNotEmpty) {
      return _configuredApiBaseUrl.trim();
    }

    // Web debug can reach the developer machine through the browser host.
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

    // Mobile localhost points at the device, not the developer machine.
    return _productionApiBaseUrl;
  }
}
