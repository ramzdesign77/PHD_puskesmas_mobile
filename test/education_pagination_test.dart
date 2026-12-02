import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:klinik_sanitasi_mobile/models/education_article.dart';
import 'package:klinik_sanitasi_mobile/services/api_service.dart';
import 'package:klinik_sanitasi_mobile/theme/app_theme.dart';
import 'package:klinik_sanitasi_mobile/views/public/home_view.dart';

void main() {
  testWidgets('pull-to-refresh reloads education from page one', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final apiService = _PagedArticlesApiService();
    await tester.pumpWidget(_home(apiService));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.ensureVisible(find.text('Artikel Edukasi'));
    await tester.pump(const Duration(milliseconds: 450));

    final listFinder = find.byKey(const Key('education_articles_list'));
    final controller = tester.widget<ListView>(listFinder).controller!;
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(apiService.requestedPages, [1, 2]);

    final refreshIndicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await refreshIndicator.onRefresh();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(apiService.requestedPages, [1, 2, 1]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'education list lazily appends ten string-ID articles without pagination controls',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final apiService = _PagedArticlesApiService();
      await tester.pumpWidget(_home(apiService));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.ensureVisible(find.text('Artikel Edukasi'));
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('Artikel EDU-01'), findsOneWidget);
      expect(find.text('Artikel EDU-02'), findsOneWidget);
      expect(find.byKey(const Key('education_page_0')), findsNothing);
      expect(find.byKey(const Key('education_next_page')), findsNothing);
      expect(apiService.requestedPages, [1]);

      final listFinder = find.byKey(const Key('education_articles_list'));
      await tester.drag(listFinder, const Offset(-6000, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();

      expect(apiService.requestedPages, [1, 2]);
      final controller = tester.widget<ListView>(listFinder).controller!;
      controller.jumpTo(9 * 236);
      await tester.pump();
      expect(find.text('Artikel EDU-10'), findsOneWidget);

      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      expect(find.text('Artikel EDU-20'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _home(_PagedArticlesApiService apiService) => MaterialApp(
  theme: AppTheme.light,
  home: HomeView(
    apiService: apiService,
    greetingName: 'Warga',
    onOpenReports: () {},
    onOpenTracking: () {},
  ),
);

class _PagedArticlesApiService extends ApiService {
  final List<int> requestedPages = [];

  @override
  Future<EducationArticlePage> getArticlePage({int page = 1}) async {
    requestedPages.add(page);
    final ids = page == 1
        ? [for (var index = 1; index <= 10; index++) _educationId(index)]
        : [
            _educationId(10),
            for (var index = 11; index <= 20; index++) _educationId(index),
          ];
    return (
      articles: [
        for (final id in ids)
          EducationArticle(
            id: page == 1 && id == ids.first ? 0 : id,
            title: 'Artikel $id',
            category: 'Edukasi',
            excerpt: 'Ringkasan artikel $id',
            content: 'Konten artikel $id',
          ),
      ],
      currentPage: page,
      lastPage: 2,
      perPage: 10,
      total: 20,
      hasMore: page < 2,
    );
  }
}

String _educationId(int index) => 'EDU-${index.toString().padLeft(2, '0')}';
