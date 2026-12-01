import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/metadata/metadata_provider.dart';
import 'package:libiko/core/metadata/metadata_service.dart';
import 'package:libiko/core/models/work.dart';
import 'package:libiko/core/theme/app_theme.dart';
import 'package:libiko/core/widgets/adaptive_grid.dart';
import 'package:libiko/core/widgets/search_toolbar.dart';
import 'package:libiko/modules/anime/anime_providers.dart';
import 'package:libiko/modules/anime/anime_search.dart';

Work _work(String title) => Work(
    id: title,
    sourceId: 'fake',
    sourceName: 'fake',
    type: WorkType.anime,
    title: title);

class _SearchService extends MetadataService {
  final requests = <String, Completer<List<Work>>>{};
  @override
  Future<List<Work>> search(String keyword, {int page = 1}) =>
      requests.putIfAbsent(keyword, Completer<List<Work>>.new).future;
}

class _TagSearchService extends MetadataService {
  final pages = <int>[];

  @override
  Future<AnimeTagPage> searchByTag(String tag,
      {required String sourceId, int page = 1}) async {
    pages.add(page);
    return switch (page) {
      1 => AnimeTagPage([for (var i = 1; i <= 20; i++) _work('番剧 $i')],
          hasNextPage: true),
      2 => AnimeTagPage([_work('番剧 20'), _work('番剧 21')], hasNextPage: false),
      _ => throw StateError('Unexpected page $page'),
    };
  }
}

Widget _app(_SearchService service, {ThemeData? theme, double scale = 1}) =>
    ProviderScope(
      overrides: [metadataServiceProvider.overrideWithValue(service)],
      child: MaterialApp(
          theme: theme ?? buildAppTheme(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: const AnimeSearchPage(initialKeyword: '旧关键词')),
    );

void main() {
  testWidgets('scrolling appends the next tag page and stops at the end',
      (tester) async {
    final service = _TagSearchService();
    await tester.pumpWidget(ProviderScope(
      overrides: [metadataServiceProvider.overrideWithValue(service)],
      child: const MaterialApp(
          home: AnimeSearchPage.byTag(tag: '科幻', tagSourceId: 'bangumi')),
    ));
    await tester.pumpAndSettle();
    expect(service.pages, [1]);
    final grid = find.byType(SliverAdaptiveGrid);
    expect(tester.widget<SliverAdaptiveGrid>(grid).itemCount, 20);
    expect(find.byType(SearchResultSummary), findsNothing);

    final scrollView = find.byType(CustomScrollView);
    await tester.drag(scrollView, const Offset(0, -4000));
    await tester.pumpAndSettle();
    expect(service.pages, [1, 2]);
    expect(tester.widget<SliverAdaptiveGrid>(grid).itemCount, 21);
    expect(find.byType(SearchResultSummary), findsNothing);

    await tester.drag(scrollView, const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('番剧 21'), findsOneWidget);
    expect(find.text('已显示全部结果'), findsOneWidget);
    expect(service.pages, [1, 2]);
  });

  testWidgets('a late older search cannot replace the latest results',
      (tester) async {
    final service = _SearchService();
    await tester.pumpWidget(_app(service));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '新关键词');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    service.requests['新关键词']!.complete([_work('最新搜索结果')]);
    await tester.pumpAndSettle();
    expect(find.text('最新搜索结果'), findsOneWidget);
    service.requests['旧关键词']!.complete([_work('过时搜索结果')]);
    await tester.pumpAndSettle();
    expect(find.text('最新搜索结果'), findsOneWidget);
    expect(find.text('过时搜索结果'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets(
        '320px ${dark ? "dark" : "light"} search supports enlarged text and clear input',
        (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = _SearchService();
      await tester.pumpWidget(_app(service,
          theme: dark ? buildAppDarkTheme() : buildAppTheme(), scale: 1.8));
      await tester.pump();
      service.requests['旧关键词']!.complete([_work('足够长的搜索结果用于验证标题换行')]);
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultSummary), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('清空输入'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
      expect(find.text('足够长的搜索结果用于验证标题换行'), findsOneWidget);
      expect(find.byTooltip('清空输入'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
