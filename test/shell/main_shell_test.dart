import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:libiko/core/metadata/metadata_provider.dart';
import 'package:libiko/modules/anime/anime_providers.dart';
import 'package:libiko/modules/game/game_search.dart';
import 'package:libiko/modules/game/game_providers.dart';
import 'package:libiko/shell/app_sidebar.dart';
import 'package:libiko/shell/main_shell.dart';
import 'package:libiko/shell/app_bottom_bar.dart';
import 'package:libiko/core/storage/database.dart';
import 'package:libiko/core/widgets/window_controls.dart';

void main() {
  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('window_manager'),
            (call) async => call.method == 'isMaximized' ? false : null);
    SharedPreferences.setMockInitialValues({});
    await AppDatabase.init();
  });

  testWidgets('window buttons highlight all the way to the title bar top',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        animeFeedProvider(AnimeFeed.trending).overrideWith((ref) async => []),
      ],
      child: const MaterialApp(home: MainShell()),
    ));
    await tester.pump();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(0, 100));
    addTearDown(mouse.removePointer);
    final buttons = find.byType(WindowButton);
    expect(buttons, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      final button = buttons.at(i);
      final bounds = tester.getRect(button);
      expect(bounds.top, 0);
      expect(bounds.height, 56);
      final background =
          find.descendant(of: button, matching: find.byType(ColoredBox));
      Color color() => tester.widget<ColoredBox>(background).color;
      expect(color(), Colors.transparent);
      await mouse.moveTo(Offset(bounds.center.dx, bounds.top + 1));
      await tester.pump();
      expect(
          color(), i == 2 ? const Color(0xFFE81123) : const Color(0x0D000000));
      await mouse.moveTo(const Offset(0, 100));
      await tester.pump();
      expect(color(), Colors.transparent);
    }
  });

  testWidgets(
      'switching modules cross-fades while keeping visited pages mounted',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: MainShell()),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    double targetOpacity(int i) => tester
        .widget<AnimatedOpacity>(find.byKey(ValueKey('module-page-$i')))
        .opacity;

    double renderedOpacity(int i) => tester
        .widget<FadeTransition>(find
            .descendant(
                of: find.byKey(ValueKey('module-page-$i')),
                matching: find.byType(FadeTransition))
            .first)
        .opacity
        .value;

    final first = tester
        .widget<AnimatedOpacity>(find.byKey(const ValueKey('module-page-0')));
    expect(first.duration, const Duration(milliseconds: 250));
    expect(first.curve, Curves.easeInOut);
    expect(targetOpacity(0), 1.0);
    for (var i = 1; i < 4; i++) {
      expect(find.byKey(ValueKey('module-page-$i')), findsNothing);
    }

    await tester.tap(find.descendant(
      of: find.byType(AppSidebar),
      matching: find.text('漫画'),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(renderedOpacity(0), greaterThan(0.0));
    expect(renderedOpacity(0), lessThan(1.0));
    expect(renderedOpacity(1), 1.0);

    await tester.pump(const Duration(milliseconds: 300));
    expect(renderedOpacity(0), 0.0);
    expect(renderedOpacity(1), 1.0);
    expect(targetOpacity(0), 0.0);
    expect(targetOpacity(1), 1.0);

    await tester.tap(find.descendant(
      of: find.byType(AppSidebar),
      matching: find.text('动漫'),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(renderedOpacity(0), greaterThan(0.0));
    expect(renderedOpacity(0), lessThan(1.0));
    expect(renderedOpacity(1), greaterThan(0.0));
    expect(renderedOpacity(1), lessThan(1.0));

    await tester.pump(const Duration(milliseconds: 300));
    expect(renderedOpacity(0), 1.0);
    expect(renderedOpacity(1), 0.0);

    expect(find.byKey(const ValueKey('module-page-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('module-page-1')), findsOneWidget);
    for (var i = 2; i < 4; i++) {
      expect(find.byKey(ValueKey('module-page-$i')), findsNothing);
    }
  });

  testWidgets('game tab exposes the search entry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: MainShell()),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.descendant(
      of: find.byType(AppSidebar),
      matching: find.text('游戏'),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    final searchButton = find.byWidgetPredicate((w) =>
        w is IconButton &&
        w.icon is Icon &&
        (w.icon as Icon).icon == Icons.search_rounded);
    expect(searchButton, findsOneWidget);

    await tester.tap(searchButton);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.byType(GameSearchPage), findsOneWidget);
  });

  testWidgets('desktop navigation can be collapsed and restored',
      (tester) async {
    await tester
        .pumpWidget(const ProviderScope(child: MaterialApp(home: MainShell())));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byKey(const ValueKey('sidebar-panel'))).width,
        AppSidebar.width);
    await tester.tap(find.byKey(const ValueKey('sidebar-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
        tester.getSize(find.byKey(const ValueKey('sidebar-panel'))).width, 0);
    await tester.tap(find.byKey(const ValueKey('sidebar-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getSize(find.byKey(const ValueKey('sidebar-panel'))).width,
        AppSidebar.width);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320px layout switches to bottom navigation without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
        overrides: [gameSourcesProvider.overrideWithValue([])],
        child: const MaterialApp(home: MainShell())));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AppSidebar), findsNothing);
    expect(find.byType(AppBottomBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(
        of: find.byType(AppBottomBar), matching: find.text('游戏')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('module-page-3')), findsOneWidget);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
