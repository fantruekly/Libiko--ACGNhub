import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/models/work.dart';
import 'package:libiko/core/video/cancellation.dart';
import 'package:libiko/core/video/cross_source_recovery.dart';
import 'package:libiko/core/video/video_source.dart';
import 'package:libiko/modules/anime/anime_playback_panel.dart';

void main() {
  testWidgets('ignores a replaced source request and plays the selected line',
      (tester) async {
    final slowSource = _Source('slow', '慢源');
    final otherSource = _Source('other', '备用源');
    const work = Work(
      id: 'anime-1',
      sourceId: 'catalog',
      sourceName: '目录',
      type: WorkType.anime,
      title: '动画标题',
      summary: '动画简介',
      tags: ['奇幻'],
    );
    final playing = [_episode('main', 'main', '默认线路', '正在播放的剧集')];
    const item = VideoItem(
      id: 'item',
      title: '匹配作品',
      detailUrl: 'https://example.test/work',
    );
    (List<VideoEpisode>, int, String)? selected;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 280,
            child: AnimePlaybackPanel(
              work: work,
              details: AnimePlaybackDetails(
                  sources: () => [
                        PlaybackSourceCandidate(slowSource, item),
                        PlaybackSourceCandidate(otherSource, item),
                      ]),
              episodes: playing,
              currentIndex: 0,
              sourceName: '当前源',
              onSelectEpisode: (episodes, index, name) {
                selected = (episodes, index, name);
              },
            ),
          ),
        ),
      ),
    ));

    expect(find.text(work.title), findsOneWidget);
    expect(find.text(work.summary!), findsOneWidget);
    expect(find.text('奇幻'), findsOneWidget);
    await tester.tap(find.text('慢源'));
    await tester.pump();
    expect(find.text('正在获取剧集…'), findsOneWidget);
    await tester.tap(find.text('备用源'));
    await tester.pump();
    expect(slowSource.cancel!.isCancelled, isTrue);
    expect(selected, isNull);

    final otherEpisodes = [
      _episode('other', 'a', '线路甲', '甲 第一话'),
      _episode('other', 'b', '线路乙', '乙 第一话'),
    ];
    otherSource.result.complete(otherEpisodes);
    slowSource.result.complete([_episode('slow', 'a', '线路甲', '过期结果')]);
    await tester.pumpAndSettle();
    expect(find.text('过期结果'), findsNothing);
    expect(find.text('甲 第一话'), findsOneWidget);
    await tester.tap(find.text('线路乙'));
    await tester.pumpAndSettle();
    expect(selected, isNull);

    await tester.tap(find.text('乙 第一话'));
    expect(selected, (otherEpisodes, 1, '备用源'));
    expect(tester.takeException(), isNull);
  });
}

VideoEpisode _episode(
        String sourceId, String lineId, String lineName, String title) =>
    VideoEpisode(
      id: '$sourceId-$lineId',
      title: title,
      index: 1,
      playUrl: 'https://example.test/episode',
      sourceId: sourceId,
      lineId: lineId,
      lineName: lineName,
      episodeKey: 'episode:1',
    );

class _Source implements VideoSource {
  _Source(this.id, this.name);

  @override
  final String id;
  @override
  final String name;
  @override
  final String baseUrl = 'https://example.test';
  final result = Completer<List<VideoEpisode>>();
  CancellationToken? cancel;

  @override
  Future<List<VideoEpisode>> episodes(String detailUrl,
      {CancellationToken? cancel}) {
    this.cancel = cancel;
    return result.future;
  }

  @override
  Future<List<VideoItem>> search(String keyword,
          {CancellationToken? cancel}) async =>
      [];
}
