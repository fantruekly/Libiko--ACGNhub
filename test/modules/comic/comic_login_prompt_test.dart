import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/comic/comic_source.dart';
import 'package:libiko/core/comic/models.dart';
import 'package:libiko/core/storage/database.dart';
import 'package:libiko/modules/comic/comic_detail_page.dart';
import 'package:libiko/modules/comic/comic_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _source = ComicSource(
  name: '需要登录的源',
  key: 'needlogin',
  version: '1.0.0',
  hasLogin: true,
  requireLogin: true,
);

const _optionalLoginSource = ComicSource(
  name: '可选登录的源',
  key: 'optionallogin',
  version: '1.0.0',
  hasLogin: true,
);

class _RecoveringManager extends ComicSourceManager {
  bool recovered = false;

  @override
  Future<bool> login(
      ComicSource source, String username, String password) async {
    recovered = true;
    return true;
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppDatabase.init();
  });

  testWidgets('a rejected saved session can log in and retry the same detail',
      (tester) async {
    final manager = _RecoveringManager();
    var requests = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        comicSourceManagerProvider.overrideWithValue(manager),
        comicSourcesProvider.overrideWith((ref) async => [_source]),
        comicLoginProvider('needlogin').overrideWith((ref) async => true),
        comicDetailProvider(('needlogin', '1')).overrideWith((ref) async {
          requests++;
          if (!manager.recovered) throw StateError('HTTP 401: login required');
          return const ComicDetails(id: '1', title: '重新加载成功');
        }),
      ],
      child: const MaterialApp(
        home: ComicDetailPage(
            sourceKey: 'needlogin', comicId: '1', title: '测试漫画'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('登录已过期，请重新登录'), findsOneWidget);
    await tester.tap(find.text('重新登录'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(requests, 1);
    await tester.tap(find.text('重新登录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'person@example.test');
    await tester.enterText(find.byType(TextField).at(1), 'test-password');
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('重新加载成功'), findsWidgets);
  });

  testWidgets('shows a login prompt when the source needs login',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        comicSourcesProvider.overrideWith((ref) async => [_source]),
        comicLoginProvider('needlogin').overrideWith((ref) async => false),
        comicDetailProvider(('needlogin', '1'))
            .overrideWith((ref) async => throw Exception('need login')),
      ],
      child: const MaterialApp(
        home: ComicDetailPage(
            sourceKey: 'needlogin', comicId: '1', title: '测试漫画'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('该源需要登录'), findsOneWidget);
    expect(find.text('去登录'), findsOneWidget);
    expect(find.text('加载失败'), findsNothing);
  });

  testWidgets(
      'shows a login prompt when a login-capable source returns empty details',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        comicSourcesProvider.overrideWith((ref) async => [_source]),
        comicLoginProvider('needlogin').overrideWith((ref) async => false),
        comicDetailProvider(('needlogin', '1')).overrideWith(
            (ref) async => const ComicDetails(id: '1', title: '')),
      ],
      child: const MaterialApp(
        home: ComicDetailPage(
            sourceKey: 'needlogin', comicId: '1', title: '测试漫画'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('该源需要登录'), findsOneWidget);
    expect(find.text('去登录'), findsOneWidget);
  });

  testWidgets('does not prompt when the details have usable content',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        comicSourcesProvider.overrideWith((ref) async => [_source]),
        comicLoginProvider('needlogin').overrideWith((ref) async => false),
        comicDetailProvider(('needlogin', '1')).overrideWith((ref) async =>
            const ComicDetails(id: '1', title: '有内容', chapters: {'1': '第一话'})),
      ],
      child: const MaterialApp(
        home: ComicDetailPage(
            sourceKey: 'needlogin', comicId: '1', title: '测试漫画'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('该源需要登录'), findsNothing);
    expect(find.text('去登录'), findsNothing);
  });

  testWidgets(
      'does not prompt when a login-capable source does not require login',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        comicSourcesProvider
            .overrideWith((ref) async => [_optionalLoginSource]),
        comicLoginProvider('optionallogin').overrideWith((ref) async => false),
        comicDetailProvider(('optionallogin', '1')).overrideWith(
            (ref) async => const ComicDetails(id: '1', title: '')),
      ],
      child: const MaterialApp(
        home: ComicDetailPage(
            sourceKey: 'optionallogin', comicId: '1', title: '测试漫画'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('该源需要登录'), findsNothing);
  });
}
