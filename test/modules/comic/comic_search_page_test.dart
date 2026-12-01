import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/theme/app_theme.dart';
import 'package:libiko/core/comic/comic_source.dart';
import 'package:libiko/core/comic/explore_result.dart';
import 'package:libiko/core/comic/models.dart';
import 'package:libiko/core/widgets/chip_bar.dart';
import 'package:libiko/modules/comic/comic_providers.dart';
import 'package:libiko/modules/comic/comic_search.dart';

class _FakeManager extends ComicSourceManager {
  _FakeManager(this._results);
  final Map<String, List<Comic>> _results;

  @override
  Future<ExplorePage> searchPage(ComicSource source, String keyword,
      {int page = 1, String? cursor, List<String> options = const []}) async {
    return ExplorePage(comics: _results[source.key] ?? const [], maxPage: 1);
  }
}

class _FailingManager extends ComicSourceManager {
  @override
  Future<ExplorePage> searchPage(ComicSource source, String keyword,
      {int page = 1, String? cursor, List<String> options = const []}) async {
    throw StateError('boom');
  }
}

Widget _app({ThemeData? theme, Map<String, List<Comic>>? results}) =>
    ProviderScope(
      overrides: [
        comicSourceManagerProvider.overrideWithValue(_FakeManager(results ??
            {
              'a': [const Comic(id: 'a1', title: 'A漫画')],
              'b': [const Comic(id: 'b1', title: 'B漫画')],
            })),
        comicSourcesProvider.overrideWith((ref) async => [
              ComicSource(
                  name: '源A', key: 'a', version: '1.0.0', canSearch: true),
              ComicSource(
                  name: '源B', key: 'b', version: '1.0.0', canSearch: true),
            ]),
      ],
      child: MaterialApp(
          theme: theme, home: const ComicSearchPage(initialKeyword: '测试')),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
        '320px ${dark ? "dark" : "light"} grouped search supports enlarged text',
        (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
          _app(theme: dark ? buildAppDarkTheme() : buildAppTheme()));
      await tester.pumpAndSettle();
      expect(find.text('搜索结果'), findsNothing);
      expect(find.text('A漫画'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('aggregate search labels cards with their source',
      (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    expect(find.text('A漫画'), findsOneWidget);
    expect(find.text('B漫画'), findsOneWidget);
    // 源名同时出现在筛选和卡片上。
    expect(find.text('源A'), findsNWidgets(2));
    expect(find.text('源B'), findsNWidgets(2));
  });

  testWidgets('selecting a source shows only that source', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(
        find.descendant(of: find.byType(ChipBar), matching: find.text('源B')));
    await _settle(tester);

    expect(find.text('B漫画'), findsOneWidget);
    expect(find.text('A漫画'), findsNothing);
    // 单源模式下，源名只在筛选中显示。
    expect(find.text('源B'), findsOneWidget);
  });

  testWidgets('pager and desktop resize keep whole rows and retain position',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(results: {
      'a': [for (var i = 0; i < 96; i++) Comic(id: '$i', title: '漫画 $i')],
    }));
    await tester.pumpAndSettle();

    GridView grid() => tester.widget<GridView>(find.byType(GridView));
    int columns() =>
        (grid().gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount;
    expect(columns(), 5);
    expect(grid().childrenDelegate.estimatedChildCount, 45);
    expect(find.text('漫画 0'), findsOneWidget);
    await tester.tap(find.byTooltip('下一页'));
    await tester.pumpAndSettle();
    expect(find.text('第 2 页'), findsOneWidget);
    expect(find.text('漫画 45'), findsOneWidget);

    tester.view.physicalSize = const Size(1320, 800);
    await tester.pumpAndSettle();
    expect(columns(), 7);
    expect(grid().childrenDelegate.estimatedChildCount, 42);
    expect(find.text('漫画 42'), findsOneWidget);
    expect(find.text('漫画 45'), findsOneWidget);
    await tester.tap(find.byTooltip('下一页'));
    await tester.pumpAndSettle();
    expect(find.text('第 3 页'), findsOneWidget);
    expect(grid().childrenDelegate.estimatedChildCount, 12);
    await tester.tap(find.byTooltip('下一页'));
    await tester.pumpAndSettle();
    expect(find.text('第 3 页'), findsOneWidget);
  });

  testWidgets('single-source failure names the selected source',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        comicSourceManagerProvider.overrideWithValue(_FailingManager()),
        comicSourcesProvider.overrideWith((ref) async => [
              ComicSource(
                  name: '源A', key: 'a', version: '1.0.0', canSearch: true),
              ComicSource(
                  name: '源B', key: 'b', version: '1.0.0', canSearch: true),
            ]),
      ],
      child: MaterialApp(home: const ComicSearchPage(initialKeyword: '测试')),
    ));
    await _settle(tester);
    await tester.tap(
        find.descendant(of: find.byType(ChipBar), matching: find.text('源B')));
    await _settle(tester);
    expect(find.text('源B 搜索失败'), findsOneWidget);
  });
}
