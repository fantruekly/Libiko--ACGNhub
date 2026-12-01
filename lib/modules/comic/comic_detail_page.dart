import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/comic/comic_favorite.dart';
import '../../core/comic/comic_history.dart';
import '../../core/comic/comic_source.dart';
import '../../core/comic/models.dart';
import '../../core/platform.dart';
import '../../core/services/cache_manager.dart';
import '../../core/widgets/button_grid.dart';
import '../../core/widgets/collapsible_tag_wrap.dart';
import '../../core/widgets/desktop_drag_area.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/smooth_route.dart';
import '../../core/widgets/tag_chip.dart';
import '../../core/widgets/window_controls.dart';
import 'comic_account_dialog.dart';
import 'comic_detail_skeleton.dart';
import 'comic_providers.dart';
import 'comic_reader_page.dart';
import 'comic_search.dart';

EdgeInsets _detailInsets(BuildContext context,
    {double top = 20, double bottom = 24}) {
  final side = ((MediaQuery.sizeOf(context).width - 1120) / 2)
      .clamp(16.0, double.infinity)
      .toDouble();
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

class ComicDetailPage extends ConsumerStatefulWidget {
  final String sourceKey;
  final String comicId;
  final String title;
  final String? cover;

  const ComicDetailPage({
    super.key,
    required this.sourceKey,
    required this.comicId,
    required this.title,
    this.cover,
  });

  @override
  ConsumerState<ComicDetailPage> createState() => _ComicDetailPageState();
}

class _ComicDetailPageState extends ConsumerState<ComicDetailPage> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _header(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _header() {
    final cs = Theme.of(context).colorScheme;
    final topInset = isDesktop ? 0.0 : MediaQuery.of(context).padding.top;
    return DesktopDragArea(
      child: Container(
        height: 48 + topInset,
        padding: EdgeInsets.only(left: 4, top: topInset),
        decoration: BoxDecoration(
          color: cs.surface,
          border:
              Border(bottom: BorderSide(color: cs.outlineVariant, width: 0.5)),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.pop(context),
              splashRadius: 20,
            ),
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface),
              ),
            ),
            if (isDesktop) const WindowControls(),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final async =
        ref.watch(comicDetailProvider((widget.sourceKey, widget.comicId)));
    final source =
        ref.watch(comicSourceByKeyProvider(widget.sourceKey)).valueOrNull;
    final needsLogin = source != null && source.requireLogin;
    final logged = !needsLogin ||
        (ref.watch(comicLoginProvider(widget.sourceKey)).valueOrNull ?? false);
    return async.when(
      loading: () => const ComicDetailSkeleton(),
      error: (_, __) => (needsLogin && !logged)
          ? _loginRequired(source)
          : EmptyState(
              icon: Icons.error_outline_rounded,
              message: '加载失败',
              actionLabel: '重试',
              onAction: () => ref.invalidate(
                  comicDetailProvider((widget.sourceKey, widget.comicId))),
            ),
      data: (details) => (needsLogin && !logged && _looksEmpty(details))
          ? _loginRequired(source)
          : _content(details),
    );
  }

  /// True when a detail load produced no usable content (the other way a
  /// login-required source can "fail" without throwing).
  bool _looksEmpty(ComicDetails details) =>
      details.title.trim().isEmpty && details.chapters.isEmpty;

  Widget _loginRequired(ComicSource source) {
    return EmptyState(
      icon: Icons.lock_outline_rounded,
      message: '该源需要登录',
      actionLabel: '去登录',
      onAction: () async {
        await showDialog<void>(
          context: context,
          builder: (_) => ComicAccountDialog(source: source),
        );
        ref.invalidate(comicLoginProvider(widget.sourceKey));
        ref.invalidate(comicDetailProvider((widget.sourceKey, widget.comicId)));
      },
    );
  }

  Widget _content(ComicDetails details) {
    final history = _historyEntry();
    final tags = _tagsRow(details);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _infoCard(details)),
        if (tags != null) SliverToBoxAdapter(child: tags),
        if (history != null)
          SliverToBoxAdapter(child: _continueReading(history)),
        SliverToBoxAdapter(child: _chapterSection(details)),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget? _tagsRow(ComicDetails details) {
    final tags = <String, ComicTag>{};
    if (details.namespacedTags.isEmpty) {
      for (final label in details.tags) {
        tags[label] = (label: label, namespace: null, value: null);
      }
    } else {
      final counts = <String, int>{};
      for (final tag in details.namespacedTags) {
        counts.update(tag.label, (count) => count + 1, ifAbsent: () => 1);
      }
      for (final tag in details.namespacedTags) {
        final label = counts[tag.label] == 1
            ? tag.label
            : '${tag.namespace}: ${tag.label}';
        tags[label] = tag;
      }
    }
    if (tags.isEmpty) return null;
    return Padding(
      padding: _detailInsets(context, top: 0, bottom: 12),
      child: CollapsibleTagWrap(
        tags: tags.keys.toList(),
        labelStyle: TagChip.labelStyle,
        chipHorizontalPadding: TagChip.padding.horizontal,
        chipBuilder: (label) {
          final tag = tags[label]!;
          return TagChip(
            label: label,
            onTap: !tag.canSearch
                ? null
                : () => Navigator.push(
                      context,
                      smoothRoute(ComicSearchPage.byTag(
                        sourceKey: widget.sourceKey,
                        tag: tag,
                      )),
                    ),
          );
        },
      ),
    );
  }

  Widget _infoCard(ComicDetails details) {
    final cs = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 560;
    return Padding(
      padding: _detailInsets(context, top: 20, bottom: 12),
      child: GlassSurface(
        blur: 0,
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.all(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'comic_${widget.sourceKey}_${widget.comicId}',
              child: RepaintBoundary(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: compact ? 76 : 110,
                    height: compact ? 108 : 154,
                    child: details.cover != null && details.cover!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: details.cover!,
                            fit: BoxFit.cover,
                            memCacheWidth: 300,
                            cacheManager: AppCacheManager(),
                            errorWidget: (_, __, ___) => _coverPlaceholder(cs),
                          )
                        : _coverPlaceholder(cs),
                  ),
                ),
              ),
            ),
            SizedBox(width: compact ? 14 : 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    details.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  _favoriteButton(details),
                  const SizedBox(height: 10),
                  _description(details.description, cs),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _favoriteButton(ComicDetails details) {
    final favorites = ref.watch(comicFavoritesProvider);
    final isFavorite = favorites.any(
        (f) => f.sourceKey == widget.sourceKey && f.comicId == widget.comicId);
    final cs = Theme.of(context).colorScheme;
    return FilledButton.icon(
      style: isFavorite
          ? FilledButton.styleFrom(
              backgroundColor: cs.surfaceContainerHighest,
              foregroundColor: cs.onSurfaceVariant,
            )
          : null,
      onPressed: () {
        ref.read(comicFavoritesProvider.notifier).toggle(ComicFavorite(
              sourceKey: widget.sourceKey,
              comicId: widget.comicId,
              title: details.title,
              cover: details.cover,
              addedAt: DateTime.now(),
            ));
      },
      icon: Icon(
          isFavorite
              ? Icons.bookmark_added_rounded
              : Icons.bookmark_add_outlined,
          size: 16),
      label: Text(isFavorite ? '已收藏' : '收藏',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }

  Widget _description(String? description, ColorScheme cs) {
    if (description == null || description.isEmpty) {
      return Text('暂无简介',
          style: TextStyle(
              fontSize: 13, color: cs.onSurface.withValues(alpha: 0.35)));
    }
    final needsToggle = description.length > 60;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap:
              needsToggle ? () => setState(() => _expanded = !_expanded) : null,
          child: Text(
            description,
            maxLines: _expanded ? null : 3,
            overflow: _expanded ? null : TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: cs.onSurface.withValues(alpha: 0.7)),
          ),
        ),
        if (needsToggle)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _expanded ? '收起' : '展开',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: cs.primary),
              ),
            ),
          ),
      ],
    );
  }

  Widget _chapterSection(ComicDetails details) {
    final cs = Theme.of(context).colorScheme;
    final chapters = details.chapters.entries.toList();
    return Padding(
      padding: _detailInsets(context, top: 4, bottom: 12),
      child: GlassSurface(
        blur: 0,
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        padding: const EdgeInsets.all(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('章节',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface)),
                const SizedBox(width: 10),
                Text('共 ${chapters.length} 话',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 12),
            if (chapters.isEmpty)
              _canLoadEp()
                  ? ButtonGrid(
                      children: [_chapterButton('', '开始阅读')],
                    )
                  : Text('暂无章节',
                      style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurface.withValues(alpha: 0.4)))
            else
              ButtonGrid(
                children: [
                  for (final chapter in chapters)
                    _chapterButton(chapter.key, chapter.value),
                ],
              ),
          ],
        ),
      ),
    );
  }

  bool _canLoadEp() {
    return ref
            .watch(comicSourceByKeyProvider(widget.sourceKey))
            .valueOrNull
            ?.canLoadEp ??
        false;
  }

  Widget _chapterButton(String id, String title) {
    return PillButton(label: title, onTap: () => _openReader(id));
  }

  Widget _continueReading(ComicHistoryEntry entry) {
    return Padding(
      padding: _detailInsets(context, top: 4, bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => _openReader(entry.chapterId, entry.page),
          icon: const Icon(Icons.menu_book_rounded, size: 18),
          label: const Text('继续阅读',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  ComicHistoryEntry? _historyEntry() {
    final entries = ref.watch(comicHistoryProvider);
    for (final entry in entries) {
      if (entry.sourceKey == widget.sourceKey &&
          entry.comicId == widget.comicId) {
        return entry;
      }
    }
    return null;
  }

  void _openReader(String chapterId, [int page = 0]) {
    Navigator.push(
      context,
      smoothRoute(ComicReaderPage(
        sourceKey: widget.sourceKey,
        comicId: widget.comicId,
        chapterId: chapterId,
        initialPage: page,
      )),
    );
  }

  Widget _coverPlaceholder(ColorScheme cs) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primary.withValues(alpha: 0.1),
            cs.primary.withValues(alpha: 0.04)
          ],
        ),
      ),
      child: Center(
          child: Icon(Icons.image_outlined,
              size: 24, color: cs.primary.withValues(alpha: 0.2))),
    );
  }
}
