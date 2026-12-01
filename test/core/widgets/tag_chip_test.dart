import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/theme/app_theme.dart';
import 'package:libiko/core/widgets/tag_chip.dart';

void main() {
  testWidgets('renders the label', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: TagChip(label: '热血')),
    ));
    expect(find.text('热血'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('detail tags use the blue palette and respond to hover ($dark)',
        (tester) async {
      final theme = dark ? buildAppDarkTheme() : buildAppTheme();
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              TagChip(label: '奇幻', onTap: () => taps++),
              const TagChip(label: '连载中'),
            ]),
          ),
        ),
      ));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      for (final label in ['奇幻', '连载中']) {
        final chip = find.widgetWithText(TagChip, label);
        final backgroundWidget =
            find.descendant(of: chip, matching: find.byType(AnimatedContainer));
        Color? background() =>
            (tester.widget<AnimatedContainer>(backgroundWidget).decoration
                    as BoxDecoration)
                .color;
        final resting =
            theme.colorScheme.primaryContainer.withValues(alpha: 0.78);
        expect(background(), resting);
        expect(tester.widget<Text>(find.text(label)).style?.color,
            theme.colorScheme.onPrimaryContainer);
        await mouse.moveTo(tester.getCenter(chip));
        await tester.pumpAndSettle();
        expect(background()!.a, greaterThan(resting.a));
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(background(), resting);
      }
      await tester.tap(find.text('奇幻'));
      expect(taps, 1);
    });
  }
}
