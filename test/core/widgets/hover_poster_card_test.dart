import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/game/models.dart';
import 'package:libiko/core/novel/models.dart';
import 'package:libiko/core/widgets/hover_poster_card.dart';
import 'package:libiko/modules/comic/comic_home.dart';
import 'package:libiko/modules/game/game_home.dart';
import 'package:libiko/modules/novel/novel_home.dart';

void main() {
  testWidgets('catalog cards share the lift, darkening and pointer exit',
      (tester) async {
    final cards = [
      ComicCard(title: '漫画', onTap: () {}),
      NovelCard(novel: const Novel(id: '1', title: '轻小说'), onTap: () {}),
      GameCard(game: const Game(id: '1', title: '游戏'), onTap: () {}),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final card in cards)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(width: 120, height: 180, child: card),
                ),
            ],
          ),
        ),
      ),
    ));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final cardsFinder = find.byType(HoverPosterCard);
    expect(cardsFinder, findsNWidgets(3));
    for (var i = 0; i < cards.length; i++) {
      final card = cardsFinder.at(i);
      final title = find.text(['漫画', '轻小说', '游戏'][i]);
      final cover = find.descendant(
          of: card,
          matching: find.byWidgetPredicate((widget) =>
              widget is AnimatedContainer &&
              widget.foregroundDecoration != null));
      final originalTop = tester.getTopLeft(title).dy;
      await mouse.moveTo(tester.getCenter(card));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title).dy, closeTo(originalTop - 3, 0.01));
      final hovered = tester.widget<AnimatedContainer>(cover);
      expect((hovered.foregroundDecoration as BoxDecoration).color!.a,
          greaterThan(0));
      expect((hovered.decoration as BoxDecoration).boxShadow, isNotEmpty);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title).dy, originalTop);
    }
  });

  testWidgets('reduced motion keeps the card in place while hovered',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Center(
            child: SizedBox(
              width: 120,
              height: 180,
              child: HoverPosterCard(
                cover: const SizedBox.expand(),
                captions: const [Text('标题')],
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    ));
    final title = find.text('标题');
    final top = tester.getTopLeft(title);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(HoverPosterCard)));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title), top);
  });
}
