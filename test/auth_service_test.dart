import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:klinik_sanitasi_mobile/models/user_model.dart';
import 'package:klinik_sanitasi_mobile/services/auth_service.dart';
import 'package:klinik_sanitasi_mobile/services/auth_token_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/memory_auth_token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('posts email credentials and persists token and roles', () async {
    SharedPreferences.setMockInitialValues({});
    late Uri requestUri;
    late Map<String, dynamic> requestBody;
    final client = MockClient((request) async {
      requestUri = request.url;
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'data': {
            'token': 'access-token',
            'user': {
              'id': 42,
              'name': 'Warga Contoh',
              'roles': ['WARGA'],
            },
          },
        }),
        200,
      );
    });
    final tokenStore = MemoryAuthTokenStore();
    final authService = AuthService(client: client, tokenStore: tokenStore);

    final user = await authService.login(
      identifier: ' WARGA@EXAMPLE.COM ',
      password: 'secret',
    );
    final preferences = await SharedPreferences.getInstance();

    expect(requestUri.path, endsWith('/api/v1/login'));
    expect(requestBody, {
      'login': 'warga@example.com',
      'identifier': 'warga@example.com',
      'email': 'warga@example.com',
      'password': 'secret',
    });
    expect(user.token, 'access-token');
    expect(user.accountId, '42');
    expect(user.roles, ['warga']);
    expect(tokenStore.token, 'access-token');
    expect(preferences.getString(AuthTokenStorage.legacyTokenKey), isNull);
    expect(preferences.getStringList(AuthService.rolesKey), ['warga']);
    expect(preferences.getString(AuthService.sessionRoleKey), 'warga');
    expect(preferences.getString(AuthService.userNameKey), 'Warga Contoh');
    expect(preferences.getString(AuthService.accountIdKey), '42');
  });

  test('posts username credentials using the username field', () async {
    SharedPreferences.setMockInitialValues({});
    late Map<String, dynamic> requestBody;
    final authService = AuthService(
      tokenStore: MemoryAuthTokenStore(),
      client: MockClient((request) async {
        requestBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'data': {
              'access_token': 'access-token',
              'user': {
                'roles': [
                  {'name': 'petugas'},
                ],
              },
            },
          }),
          200,
        );
      }),
    );

    final user = await authService.login(
      identifier: ' petugas1 ',
      password: 'secret',
    );

    expect(requestBody, {
      'login': 'petugas1',
      'identifier': 'petugas1',
      'username': 'petugas1',
      'password': 'secret',
    });
    expect(user.roles, ['petugas']);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(AuthService.sessionRoleKey), 'petugas');
  });

  test(
    'tries the legacy login endpoint when the v1 route is unavailable',
    () async {
      SharedPreferences.setMockInitialValues({});
      final requestPaths = <String>[];
      final authService = AuthService(
        tokenStore: MemoryAuthTokenStore(),
        client: MockClient((request) async {
          requestPaths.add(request.url.path);
          if (request.url.path == '/api/v1/login') {
            return http.Response('Not found', 404);
          }
          return http.Response(
            jsonEncode({
              'data': {
                'token': 'legacy-token',
                'user': {'role': 'warga'},
              },
            }),
            200,
          );
        }),
      );

      final user = await authService.login(
        identifier: 'warga',
        password: 'secret',
      );

      expect(requestPaths, ['/api/v1/login', '/api/auth/login']);
      expect(user.token, 'legacy-token');
      expect(user.roles, ['warga']);
    },
  );

  test('parses Laravel access_token and a singular role field', () async {
    SharedPreferences.setMockInitialValues({});
    final authService = AuthService(
      tokenStore: MemoryAuthTokenStore(),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'access_token': 'token-for-this-login',
            'user': {'name': 'Petugas Contoh', 'role': 'Petugas'},
          }),
          200,
        ),
      ),
    );

    final user = await authService.login(
      identifier: 'petugas',
      password: 'secret',
    );

    expect(user.token, 'token-for-this-login');
    expect(user.roles, ['petugas']);
    expect(user.name, 'Petugas Contoh');
  });

  test('switches accounts without retaining the previous token', () async {
    SharedPreferences.setMockInitialValues({
      'auth_user_name': 'Akun Lama',
      'auth_user_email': 'lama@example.test',
    });
    final tokenStore = MemoryAuthTokenStore()..token = 'old-token';
    final authService = AuthService(
      tokenStore: tokenStore,
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {
              'token': 'new-token',
              'user': {
                'name': 'Akun Baru',
                'roles': ['warga'],
              },
            },
          }),
          200,
        ),
      ),
    );

    await authService.login(identifier: 'warga-baru', password: 'secret');

    final preferences = await SharedPreferences.getInstance();
    expect(tokenStore.token, 'new-token');
    expect(preferences.getString(AuthTokenStorage.legacyTokenKey), isNull);
    expect(preferences.getString(AuthService.userNameKey), 'Akun Baru');
    expect(preferences.getString('auth_user_email'), isEmpty);
  });

  test(
    'login surfaces secure storage failures without saving a plain token',
    () async {
      SharedPreferences.setMockInitialValues({});
      final tokenStore = MemoryAuthTokenStore()..failWrites = true;
      final authService = AuthService(
        tokenStore: tokenStore,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': {
                'token': 'access-token',
                'user': {
                  'roles': ['warga'],
                },
              },
            }),
            200,
          ),
        ),
      );

      await expectLater(
        authService.login(identifier: 'warga', password: 'secret'),
        throwsA(isA<AuthTokenStorageException>()),
      );
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(AuthTokenStorage.legacyTokenKey), isNull);
    },
  );

  test(
    'reports whether token or role is missing from login response',
    () async {
      final authService = AuthService(
        tokenStore: MemoryAuthTokenStore(),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'data': {
                'user': {'name': 'Petugas Contoh', 'role': 'petugas'},
              },
            }),
            200,
          ),
        ),
      );

      expect(
        () => authService.login(identifier: 'petugas', password: 'secret'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            contains('Token tidak ditemukan'),
          ),
        ),
      );
    },
  );

  test('returns server error message for rejected credentials', () async {
    final authService = AuthService(
      tokenStore: MemoryAuthTokenStore(),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'message': 'Kredensial tidak valid.'}),
          401,
        ),
      ),
    );

    expect(
      () => authService.login(identifier: 'unknown', password: 'wrong'),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Kredensial tidak valid.',
        ),
      ),
    );
  });

  test('shows a friendly message when login is rate limited', () async {
    final authService = AuthService(
      tokenStore: MemoryAuthTokenStore(),
      client: MockClient(
        (_) async =>
            http.Response(jsonEncode({'message': 'Too many requests.'}), 429),
      ),
    );

    await expectLater(
      authService.login(identifier: 'warga', password: 'secret'),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Terlalu banyak percobaan, silakan tunggu 1 menit',
        ),
      ),
    );
  });

  test('copyWith preserves the custom account identifier', () {
    final user = UserModel(
      token: 'token',
      roles: const ['warga'],
      accountId: 'USR-82ab7',
    );

    expect(user.copyWith(name: 'Warga Baru').accountId, 'USR-82ab7');
  });

  test('logout clears saved authentication values only', () async {
    SharedPreferences.setMockInitialValues({
      AuthTokenStorage.legacyTokenKey: 'access-token',
      AuthService.rolesKey: ['warga'],
      AuthService.sessionRoleKey: 'warga',
      AuthService.userNameKey: 'Warga Contoh',
      'other_preference': 'keep',
    });
    final tokenStore = MemoryAuthTokenStore()..token = 'access-token';
    final authService = AuthService(tokenStore: tokenStore);

    await authService.logout();

    final preferences = await SharedPreferences.getInstance();
    expect(tokenStore.token, isNull);
    expect(preferences.getString(AuthTokenStorage.legacyTokenKey), isNull);
    expect(preferences.getStringList(AuthService.rolesKey), isNull);
    expect(preferences.getString(AuthService.sessionRoleKey), isNull);
    expect(preferences.getString(AuthService.userNameKey), isNull);
    expect(preferences.getString('other_preference'), 'keep');
  });
}
