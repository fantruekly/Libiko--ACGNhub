import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/models/work.dart';
import '../../core/services/cache_manager.dart';
import '../../core/video/cancellation.dart';
import '../../core/video/cross_source_recovery.dart';
import '../../core/video/video_source.dart';
import '../../core/widgets/tag_chip.dart';

class AnimePlaybackDetails {
  const AnimePlaybackDetails({
    required this.sources,
    this.latestWork,
    this.changes,
  });

  final List<PlaybackSourceCandidate> Function() sources;
  final Work Function()? latestWork;
  final Listenable? changes;
}

/// Browsing other sources and lines leaves the current video playing until
/// the viewer picks an episode.
class AnimePlaybackPanel extends StatefulWidget {
  const AnimePlaybackPanel({
    super.key,
    required this.work,
    required this.details,
    required this.episodes,
    required this.currentIndex,
    required this.sourceName,
    required this.onSelectEpisode,
  });

  final Work work;
  final AnimePlaybackDetails details;
  final List<VideoEpisode> episodes;
  final int currentIndex;
  final String sourceName;
  final void Function(List<VideoEpisode>, int, String) onSelectEpisode;

  @override
  State<AnimePlaybackPanel> createState() => _AnimePlaybackPanelState();
}

class _AnimePlaybackPanelState extends State<AnimePlaybackPanel> {
  PlaybackSourceCandidate? _preview;
  List<VideoEpisode>? _previewEpisodes;
  CancellationToken? _previewCancel;
  String? _lineId;
  bool _previewFailed = false;
  bool _summaryExpanded = false;

  VideoEpisode? _currentEpisode(AnimePlaybackPanel panel) =>
      panel.currentIndex >= 0 && panel.currentIndex < panel.episodes.length
          ? panel.episodes[panel.currentIndex]
          : null;

  @override
  void didUpdateWidget(covariant AnimePlaybackPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldEpisode = _currentEpisode(oldWidget);
    final episode = _currentEpisode(widget);
    if (oldEpisode?.sourceId != episode?.sourceId ||
        oldWidget.sourceName != widget.sourceName) {
      _clearPreview();
    } else if (_preview == null && oldEpisode?.lineId != episode?.lineId) {
      _lineId = null;
    }
  }

  void _clearPreview() {
    _previewCancel?.cancel();
    _previewCancel = null;
    _preview = null;
    _previewEpisodes = null;
    _previewFailed = false;
    _lineId = null;
  }

  @override
  void dispose() {
    _previewCancel?.cancel();
    super.dispose();
  }

  Future<void> _selectSource(PlaybackSourceCandidate candidate) async {
    final cancel = CancellationToken();
    setState(() {
      _clearPreview();
      _preview = candidate;
      _previewCancel = cancel;
    });
    try {
      final episodes = await candidate.source
          .episodes(candidate.item.detailUrl, cancel: cancel);
      if (!mounted || cancel.isCancelled) return;
      setState(() => _previewEpisodes = episodes);
    } catch (_) {
      if (!mounted || cancel.isCancelled) return;
      setState(() => _previewFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final changes = widget.details.changes;
    return changes == null
        ? _content(context)
        : ListenableBuilder(
            listenable: changes,
            builder: (context, _) => _content(context),
          );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final work = widget.details.latestWork?.call() ?? widget.work;
    final current = _currentEpisode(widget);
    final sourceName = widget.sourceName;
    final candidates = widget.details.sources();
    final preview = _preview;
    final episodes = preview == null ? widget.episodes : _previewEpisodes;
    final lines = <String, List<int>>{};
    if (episodes != null) {
      for (var i = 0; i < episodes.length; i++) {
        lines.putIfAbsent(episodes[i].lineId ?? '', () => []).add(i);
      }
    }
    final lineId =
        _lineId ?? (preview == null ? (current?.lineId ?? '') : null);
    final visibleEpisodes =
        lines[lineId] ?? (lines.isEmpty ? const <int>[] : lines.values.first);
    final tags = work.tags
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toSet();

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: CustomScrollView(
        key: const PageStorageKey('anime-playback-panel'),
        primary: false,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _overview(work, theme, cs),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final tag in tags) TagChip(label: tag)],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Divider(height: 1, color: cs.outlineVariant),
                  const SizedBox(height: 14),
                  Text('播放源', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (sourceName.isNotEmpty)
                        ChoiceChip(
                          label: Text(sourceName),
                          selected: preview == null,
                          onSelected: (_) => setState(_clearPreview),
                        ),
                      for (final candidate in candidates)
                        if (current?.sourceId == null
                            ? candidate.source.name != sourceName
                            : candidate.source.id != current!.sourceId)
                          ChoiceChip(
                            label: Text(candidate.source.name),
                            selected: candidate.source.id == preview?.source.id,
                            onSelected: (selected) {
                              if (selected) _selectSource(candidate);
                            },
                          ),
                    ],
                  ),
                  if (preview != null)
                    Text(
                      preview.item.title,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  const SizedBox(height: 12),
                  Text('选集', style: theme.textTheme.titleSmall),
                  if (episodes == null && !_previewFailed) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(minHeight: 2),
                    const SizedBox(height: 8),
                    const Text('正在获取剧集…'),
                  ] else if (visibleEpisodes.isEmpty) ...[
                    const SizedBox(height: 4),
                    Text(_previewFailed ? '获取剧集失败' : '暂无剧集'),
                    if (preview != null)
                      TextButton(
                        onPressed: () => _selectSource(preview),
                        child: const Text('重试'),
                      ),
                  ] else if (lines.length > 1) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final entry in lines.entries.indexed)
                          ChoiceChip(
                            label: Text(
                                episodes![entry.$2.value.first].lineName ??
                                    '线路 ${entry.$1 + 1}'),
                            selected:
                                identical(entry.$2.value, visibleEpisodes),
                            onSelected: (_) =>
                                setState(() => _lineId = entry.$2.key),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (episodes != null && visibleEpisodes.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 150,
                  mainAxisExtent: 44,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: visibleEpisodes.length,
                itemBuilder: (context, i) {
                  final index = visibleEpisodes[i];
                  final title = episodes[index].title;
                  final selected =
                      preview == null && widget.currentIndex == index;
                  return Tooltip(
                    message: title,
                    child: Semantics(
                      selected: selected,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          backgroundColor:
                              selected ? cs.primaryContainer : cs.surface,
                          foregroundColor:
                              selected ? cs.onPrimaryContainer : cs.onSurface,
                          side: BorderSide(
                              color: selected ? cs.primary : cs.outlineVariant),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          if (selected) return;
                          widget.onSelectEpisode(episodes, index,
                              preview?.source.name ?? sourceName);
                        },
                        child: Text(title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _overview(Work work, ThemeData theme, ColorScheme cs) {
    final coverUrl = work.coverUrl;
    final summary = work.summary?.trim();
    final placeholder = ColoredBox(
      color: cs.surfaceContainerHigh,
      child: Icon(Icons.movie_outlined, color: cs.onSurfaceVariant),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 62,
            height: 87,
            child: coverUrl == null || coverUrl.isEmpty
                ? placeholder
                : CachedNetworkImage(
                    imageUrl: coverUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 180,
                    cacheManager: AppCacheManager(),
                    placeholder: (_, __) => placeholder,
                    errorWidget: (_, __, ___) => placeholder,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                work.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 5),
              _summary(
                summary == null || summary.isEmpty ? '暂无简介' : summary,
                theme.textTheme.bodySmall!.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summary(String summary, TextStyle style) {
    const previewLines = 3;
    return LayoutBuilder(builder: (context, constraints) {
      final painter = TextPainter(
        text: TextSpan(text: summary, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: previewLines,
      )..layout(maxWidth: constraints.maxWidth);
      final canExpand = painter.didExceedMaxLines;
      painter.dispose();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary,
            style: style,
            maxLines: _summaryExpanded ? null : previewLines,
            overflow: _summaryExpanded ? null : TextOverflow.ellipsis,
          ),
          if (canExpand)
            TextButton(
              onPressed: () =>
                  setState(() => _summaryExpanded = !_summaryExpanded),
              child: Text(_summaryExpanded ? '收起简介' : '展开简介'),
            ),
        ],
      );
    });
  }
}
