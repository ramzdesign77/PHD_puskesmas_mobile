// This is a basic Flutter widget test.

//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:klinik_sanitasi_mobile/main.dart';
import 'package:klinik_sanitasi_mobile/models/education_article.dart';
import 'package:klinik_sanitasi_mobile/models/ticket_status.dart';
import 'package:klinik_sanitasi_mobile/models/user_model.dart';
import 'package:klinik_sanitasi_mobile/models/village.dart';
import 'package:klinik_sanitasi_mobile/services/api_service.dart';
import 'package:klinik_sanitasi_mobile/services/auth_service.dart';
import 'package:klinik_sanitasi_mobile/services/auth_token_storage.dart';
import 'package:klinik_sanitasi_mobile/services/profile_service.dart';
import 'package:klinik_sanitasi_mobile/views/public/tracking_view.dart';

import 'support/memory_auth_token_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('app flow: splash opens login and login opens registration', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(apiService: _FakeApiService()));

    expect(find.text('E-Klinik Sanitasi'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await _pumpAnimations(tester);

    expect(find.text('Masuk ke Akun'), findsOneWidget);
    await tester.ensureVisible(find.text('Daftar'));
    await _pumpAnimations(tester);
    await tester.tap(find.text('Daftar'));
    await _pumpAnimations(tester);

    expect(find.text('Buat Akun'), findsOneWidget);
    expect(find.text('Konfirmasi Kata Sandi'), findsOneWidget);
  });

  testWidgets('splash restores the saved officer role', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'auth_role': 'admin',
      'auth_user_name': 'Petugas Contoh',
    });
    await tester.pumpWidget(MyApp(apiService: _FakeApiService()));
    await tester.pump(const Duration(seconds: 2));
    await _pumpAnimations(tester);

    expect(find.text('KLINIK SANITASI'), findsOneWidget);
    expect(find.text('Halo, Petugas Contoh'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Jadwal'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });

  testWidgets('existing home shell remains available', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(apiService: _FakeApiService()));
    await tester.pump(const Duration(seconds: 2));
    await _pumpAnimations(tester);

    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamed('/home');
    await _pumpUntilVisible(tester, find.text('KLINIK SANITASI'));

    expect(find.text('KLINIK SANITASI'), findsOneWidget);
    expect(find.text('Halo, Warga'), findsOneWidget);
    expect(find.text('Kampanye Sanitasi'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Lapor Pengaduan'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Lapor Pengaduan'), findsOneWidget);
    expect(find.text('Laporan Saya'), findsOneWidget);
    expect(find.text('Artikel STBM'), findsOneWidget);
    expect(find.text('KAMPANYE SANITASI'), findsWidgets);
    expect(find.text('Pilar STBM'), findsOneWidget);
    expect(find.text('Lacak'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Sesi pengguna tidak ditemukan.'), findsOneWidget);
  });

  testWidgets('Warga can open the tracking tab from the main shell', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'test-token',
      'auth_role': 'warga',
      'auth_user_name': 'Warga Contoh',
    });
    await tester.pumpWidget(MyApp(apiService: _FakeApiService()));
    await tester.pump(const Duration(seconds: 2));
    await _pumpUntilVisible(tester, find.text('KLINIK SANITASI'));

    await tester.tap(find.text('Lacak'));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Lacak laporan'), findsOneWidget);
    expect(find.byType(TrackingView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile logout clears the session and returns to login', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      AuthTokenStorage.legacyTokenKey: 'test-token',
      AuthService.rolesKey: ['warga'],
      AuthService.sessionRoleKey: 'warga',
      AuthService.userNameKey: 'Warga Contoh',
    });
    final tokenStore = MemoryAuthTokenStore()..token = 'test-token';
    await tester.pumpWidget(
      MyApp(
        apiService: _FakeApiService(tokenStore: tokenStore),
        authService: _FakeLogoutAuthService(tokenStore),
        profileService: ProfileService(
          tokenStore: tokenStore,
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'data': {
                  'user': {
                    'nama_lengkap': 'Warga Contoh',
                    'username': 'warga',
                    'email': 'warga@example.com',
                  },
                },
              }),
              200,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await _pumpUntilVisible(tester, find.text('KLINIK SANITASI'));

    await tester.tap(find.text('Profil'));
    await _pumpUntilVisible(tester, find.text('Keluar'));
    await tester.drag(
      find.byKey(const Key('profile_settings_scroll')),
      const Offset(0, -300),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Keluar'), findsOneWidget);

    await tester.tap(find.text('Keluar'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Anda yakin ingin keluar dari akun ini?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Keluar'));
    await _pumpUntilVisible(tester, find.text('Masuk ke Akun'));

    expect(find.text('Masuk ke Akun'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(AuthTokenStorage.legacyTokenKey), isNull);
    expect(preferences.getString(AuthService.rolesKey), isNull);
    expect(preferences.getString(AuthService.sessionRoleKey), isNull);
    expect(preferences.getString(AuthService.userNameKey), isNull);
  });

  testWidgets('petugas role opens the field dashboard', (
    WidgetTester tester,
  ) async {
    await _openLogin(tester, const ['petugas']);
    await _submitLogin(tester);

    expect(find.text('KLINIK SANITASI'), findsOneWidget);
    expect(find.text('Halo, Petugas Contoh'), findsOneWidget);
    expect(find.text('Ringkasan Tugas Lapangan Hari Ini:'), findsOneWidget);
    final headerSize = tester.getSize(
      find.byKey(const Key('officer_header_background')),
    );
    final viewportWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(headerSize.width, greaterThan(viewportWidth - 48));
    expect(headerSize.width, lessThan(viewportWidth));
  });

  testWidgets('admin role opens the field dashboard', (
    WidgetTester tester,
  ) async {
    await _openLogin(tester, const ['admin']);
    await _submitLogin(tester);

    expect(find.text('KLINIK SANITASI'), findsOneWidget);
    expect(find.text('Halo, Petugas Contoh'), findsOneWidget);
  });

  testWidgets('login shows a water spinner while authentication is pending', (
    WidgetTester tester,
  ) async {
    final loginResult = Completer<UserModel>();
    await tester.pumpWidget(
      MyApp(
        apiService: _FakeApiService(),
        authService: _PendingAuthService(loginResult.future),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await _pumpAnimations(tester);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'warga@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');
    await tester.tap(find.text('Login'));
    await tester.pump();

    expect(find.text('Memproses...'), findsOneWidget);
    expect(find.byKey(const Key('water_loading_spinner')), findsOneWidget);

    loginResult.complete(
      UserModel(token: 'test-token', roles: const ['unknown']),
    );
    await tester.pump();
  });

  testWidgets('warga role opens the existing public home', (
    WidgetTester tester,
  ) async {
    await _openLogin(tester, const ['warga']);
    await _submitLogin(tester);

    expect(find.text('KLINIK SANITASI'), findsOneWidget);
    expect(find.text('Kampanye Sanitasi'), findsOneWidget);
  });

  testWidgets('registration validates confirmation and consent', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MyApp(apiService: _FakeApiService()));
    await tester.pump(const Duration(seconds: 2));
    await _pumpAnimations(tester);
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await _pumpUntilVisible(tester, find.text('Buat Akun'));

    final villageDropdown = find.byType(DropdownButtonFormField<Village>);
    await tester.ensureVisible(villageDropdown);
    await tester.tap(villageDropdown);
    await _pumpAnimations(tester);
    await tester.tap(find.text('Sumbersari').last);
    await _pumpAnimations(tester);

    final fields = find.byType(TextFormField);

    Future<void> enterField(int index, String value) async {
      await tester.ensureVisible(fields.at(index));
      await tester.enterText(fields.at(index), value);
    }

    await enterField(0, 'Siti Aminah');
    await enterField(1, 'siti');
    await enterField(2, 'siti@example.com');
    await enterField(3, '081234567890');
    await enterField(4, 'password123');
    await enterField(5, 'different123');
    tester.testTextInput.hide();
    await _pumpAnimations(tester);
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await _pumpUntilVisible(tester, find.text('Buat Akun'));

    expect(find.text('Kata sandi tidak cocok.'), findsOneWidget);

    await enterField(5, 'password123');
    tester.testTextInput.hide();
    await _pumpAnimations(tester);
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await _pumpAnimations(tester);
    expect(
      find.text('Persetujuan wajib diberikan untuk mendaftar.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await enterField(3, '');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await _pumpAnimations(tester);

    expect(find.text('Nomor telepon wajib diisi.'), findsOneWidget);

    await enterField(3, '081234567890');
    tester.testTextInput.hide();
    await _pumpAnimations(tester);
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await _pumpAnimations(tester);

    expect(
      find.text('Autentikasi belum terhubung ke backend.'),
      findsOneWidget,
    );
  });
}

Future<void> _openLogin(WidgetTester tester, List<String> roles) async {
  await tester.pumpWidget(
    MyApp(apiService: _FakeApiService(), authService: _FakeAuthService(roles)),
  );
  await tester.pump(const Duration(seconds: 2));
  await _pumpAnimations(tester);
  expect(find.text('Masuk ke Akun'), findsOneWidget);
}

Future<void> _submitLogin(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'warga@example.com');
  await tester.enterText(find.byType(TextFormField).at(1), 'password123');
  await tester.tap(find.text('Login'));
  await _pumpUntilVisible(tester, find.text('KLINIK SANITASI'));
}

Future<void> _pumpUntilVisible(WidgetTester tester, Finder finder) async {
  for (var frame = 0; frame < 20 && finder.evaluate().isEmpty; frame++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(finder, findsOneWidget);
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _pumpAnimations(WidgetTester tester) async {
  for (var frame = 0; frame < 3; frame++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

class _FakeApiService extends ApiService {
  _FakeApiService({MemoryAuthTokenStore? tokenStore})
    : super(tokenStore: tokenStore ?? MemoryAuthTokenStore());

  @override
  Future<Map<String, dynamic>> register({
    required String namaLengkap,
    required String username,
    required String email,
    required String password,
    required String phone,
    required String villageId,
  }) async {
    throw const ApiException('Autentikasi belum terhubung ke backend.');
  }

  @override
  Future<EducationArticlePage> getArticlePage({int page = 1}) async => (
    articles: <EducationArticle>[],
    currentPage: page,
    lastPage: page,
    perPage: 10,
    total: 0,
    hasMore: false,
  );

  @override
  Future<List<Village>> getVillages() async => const [
    Village(id: 'DSA-SUMBERSARI', name: 'Sumbersari'),
  ];

  @override
  Future<TicketStatus> getTicket(String code) async {
    throw const ApiException('Kode tiket tidak ditemukan.');
  }
}

class _FakeAuthService extends AuthService {
  _FakeAuthService(this.roles) : super(tokenStore: MemoryAuthTokenStore());

  final List<String> roles;

  @override
  Future<UserModel> login({
    required String identifier,
    required String password,
  }) async =>
      UserModel(token: 'test-token', roles: roles, name: 'Petugas Contoh');
}

class _FakeLogoutAuthService extends AuthService {
  _FakeLogoutAuthService(MemoryAuthTokenStore tokenStore)
    : super(tokenStore: tokenStore);
}

class _PendingAuthService extends AuthService {
  _PendingAuthService(this.result);

  final Future<UserModel> result;

  @override
  Future<UserModel> login({
    required String identifier,
    required String password,
  }) => result;
}
