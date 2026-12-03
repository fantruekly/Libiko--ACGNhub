import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform.dart';
import '../../core/widgets/adaptive_grid.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/load_failure.dart';
import '../../core/widgets/slow_load_notice.dart';
import '../../core/widgets/pager_bar.dart';
import '../../core/widgets/shimmer_loader.dart';
import '../../core/widgets/smooth_route.dart';
import '../../core/widgets/search_toolbar.dart';
import 'novel_detail_page.dart';
import 'novel_home.dart';
import 'novel_providers.dart';

class NovelSearchPage extends ConsumerStatefulWidget {
  final String? initialKeyword;
  final String? tag;
  final String? sourceKey;

  const NovelSearchPage({super.key, this.initialKeyword})
      : tag = null,
        sourceKey = null;

  const NovelSearchPage.byTag(
      {super.key, required String this.tag, required String this.sourceKey})
      : initialKeyword = null;

  @override
  ConsumerState<NovelSearchPage> createState() => _NovelSearchPageState();
}

class _NovelSearchPageState extends ConsumerState<NovelSearchPage> {
  static const _padding = EdgeInsets.fromLTRB(16, 8, 16, 24);
  double get _titleExtent => widget.tag == null ? 84 : 52;
  final _ctrl = TextEditingController();
  String _keyword = '';
  int _anchor = 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialKeyword?.trim() ?? '';
    if (initial.isNotEmpty) {
      _ctrl.text = initial;
      _keyword = initial;
    }
  }

  void _search() {
    final k = _ctrl.text.trim();
    if (k.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _keyword = k;
      _anchor = 0;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = widget.tag;
    final source = tag == null
        ? null
        : ref.watch(novelSourceManagerProvider).byId(widget.sourceKey!);
    final sources = tag == null
        ? ref.watch(novelSourcesProvider)
        : [if (source != null) source];
    final names = {for (final entry in sources) entry.id: entry.name};
    return Scaffold(
      appBar: tag == null
          ? null
          : AppBar(
              title: Text(source == null ? tag : '$tag · ${source.name}',
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: Column(
          children: [
            if (tag == null) _searchBar(),
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final grid = responsivePosterGridDelegate(
                    context,
                    constraints.maxWidth - _padding.horizontal,
                    2 / 3,
                    _titleExtent,
                    mobileColumns: isDesktop ? null : mobilePosterColumns);
                return _body(names, grid);
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _searchBar() => SearchToolbar(
        controller: _ctrl,
        hintText: '搜索轻小说...',
        autofocus: widget.initialKeyword == null,
        onSearch: _search,
      );
  Widget _body(Map<String, String> names,
      SliverGridDelegateWithFixedCrossAxisCount grid) {
    final tag = widget.tag;
    final query = tag ?? _keyword;
    if (query.isEmpty) {
      return const EmptyState(
          icon: Icons.search_rounded, message: '输入关键词搜索轻小说');
    }
    if (names.isEmpty) {
      return const EmptyState(
          icon: Icons.extension_off_rounded, message: '轻小说源不可用');
    }
    final size = 48 ~/ grid.crossAxisCount * grid.crossAxisCount;
    final page = _anchor ~/ size;
    final start = page * size;
    final end = start + size;
    final results = <NovelSearchResult>[];
    final seen = <(String, String)>{};
    final failed = <NovelSearchRequest, Object>{};
    var pending = false;
    var active = names.keys.toList();
    for (var sourcePage = 1;
        active.isNotEmpty && results.length <= end && !pending;
        sourcePage++) {
      final next = <String>[];
      for (final sourceId in active) {
        final request = (sourceId, query, tag != null, sourcePage);
        final state = ref.watch(novelSearchPageProvider(request));
        if (state.isLoading) {
          pending = true;
        } else if (state.hasError) {
          failed[request] = state.error!;
        } else {
          final data = state.requireValue;
          final before = results.length;
          for (final novel in data.items) {
            if (seen
                .add((sourceId, novel.id.isEmpty ? novel.title : novel.id))) {
              results.add(NovelSearchResult(novel: novel, sourceKey: sourceId));
            }
          }
          if (data.hasMore && results.length > before) next.add(sourceId);
        }
      }
      active = next;
    }
    void retry() {
      for (final request in failed.keys) {
        ref.invalidate(novelSearchPageProvider(request));
      }
    }

    final items = results.skip(start).take(size).toList();
    final Widget content;
    if (items.isNotEmpty) {
      content = SlowLoadNotice(
        key: ValueKey((query, start)),
        pending: pending,
        child: _grid(items, names, grid, (query, start)),
      );
    } else if (pending) {
      content = ShimmerLoader.grid(
        grid: grid,
        padding: _padding,
        showSource: tag == null,
      );
    } else if (failed.isNotEmpty) {
      content = LoadFailure(
        error: failed.length == 1 ? failed.values.single : StateError('搜索失败'),
        fallbackMessage: tag == null ? '轻小说搜索失败' : '标签搜索失败',
        onRetry: retry,
      );
    } else {
      content = EmptyState(
          icon: Icons.search_off_rounded,
          message: tag == null ? '没有找到轻小说' : '没有找到带「$tag」标签的轻小说');
    }

    return Column(
      children: [
        if (pending && items.isNotEmpty)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(child: content),
        if (!pending && items.isNotEmpty && failed.isNotEmpty)
          TextButton(onPressed: retry, child: const Text('有结果加载失败，重试')),
        if (page > 0 || items.isNotEmpty)
          PagerBar(
            label: '第 ${page + 1} 页',
            onPrevious:
                page == 0 ? null : () => setState(() => _anchor = start - size),
            onNext: !pending && results.length > end
                ? () => setState(() => _anchor = end)
                : null,
          ),
      ],
    );
  }

  Widget _grid(List<NovelSearchResult> results, Map<String, String> names,
      SliverGridDelegateWithFixedCrossAxisCount grid, (String, int) position) {
    final showSourceAndAuthor = widget.tag == null;
    return GridView.builder(
      key: ValueKey(position),
      gridDelegate: grid,
      itemCount: results.length,
      padding: _padding,
      itemBuilder: (_, i) {
        final r = results[i];
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showSourceAndAuthor) ...[
                Text('来源：${names[r.sourceKey] ?? r.sourceKey}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary)),
                const SizedBox(height: 4),
              ],
              Expanded(
                  child: NovelCard(
                novel: r.novel,
                heroTag: 'novel_${r.sourceKey}_${r.novel.id}',
                onTap: () => Navigator.push(
                  context,
                  smoothRoute(NovelDetailPage(
                    sourceKey: r.sourceKey,
                    novelId: r.novel.id,
                    title: r.novel.title,
                    cover: r.novel.coverUrl,
                  )),
                ),
              )),
              if (showSourceAndAuthor &&
                  (r.novel.author?.trim().isNotEmpty ?? false))
                Text('作者：${r.novel.author}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11)),
              if (r.novel.extra['version'] is String)
                Text('版本：${r.novel.extra['version']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11)),
            ]);
      },
    );
  }
}
