import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/comic/comic_source.dart';
import '../../core/comic/models.dart';
import '../../core/platform.dart';
import '../../core/widgets/adaptive_grid.dart';
import '../../core/widgets/chip_bar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/load_failure.dart';
import '../../core/widgets/pager_bar.dart';
import '../../core/widgets/search_toolbar.dart';
import '../../core/widgets/shimmer_loader.dart';
import '../../core/widgets/smooth_route.dart';
import 'comic_detail_page.dart';
import 'comic_load_failure.dart';
import 'comic_home.dart';
import 'comic_providers.dart';

class ComicSearchPage extends ConsumerStatefulWidget {
  const ComicSearchPage({super.key, this.initialKeyword})
      : tag = null,
        sourceKey = null;

  const ComicSearchPage.byTag(
      {super.key, required ComicTag this.tag, required String this.sourceKey})
      : initialKeyword = null;

  final String? initialKeyword;
  final ComicTag? tag;
  final String? sourceKey;

  @override
  ConsumerState<ComicSearchPage> createState() => _ComicSearchPageState();
}

class _ComicSearchPageState extends ConsumerState<ComicSearchPage> {
  static const _gridPadding = EdgeInsets.fromLTRB(16, 8, 16, 24);
  static const _basePageSize = 48;
  final _ctrl = TextEditingController();
  String _keyword = '';
  String? _selectedSourceKey;
  int _anchor = 0;

  @override
  void initState() {
    super.initState();
    _ctrl.text = widget.initialKeyword?.trim() ?? '';
    _keyword = _ctrl.text;
  }

  void _search() {
    final keyword = _ctrl.text.trim();
    if (keyword.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _keyword = keyword;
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
    final sources = ref.watch(comicSourcesProvider);
    final searchable = (sources.valueOrNull ?? const <ComicSource>[])
        .where((source) => source.canSearch)
        .toList();
    final tagSource = tag == null
        ? null
        : ref.watch(comicSourceByKeyProvider(widget.sourceKey!)).valueOrNull;
    final selectedKey = searchable.any((s) => s.key == _selectedSourceKey)
        ? _selectedSourceKey
        : null;

    return Scaffold(
      appBar: tag == null
          ? null
          : AppBar(
              title: Text(
                tagSource == null
                    ? tag.label
                    : '${tag.label} · ${tagSource.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (tag == null) ...[
              SearchToolbar(
                controller: _ctrl,
                hintText: '搜索漫画...',
                autofocus: widget.initialKeyword == null,
                onSearch: _search,
              ),
              if (searchable.isNotEmpty)
                ChipBar(
                  labels: ['全部', for (final source in searchable) source.name],
                  selectedIndex:
                      searchable.indexWhere((s) => s.key == selectedKey) + 1,
                  onSelected: (index) => setState(() {
                    _selectedSourceKey =
                        index == 0 ? null : searchable[index - 1].key;
                    _anchor = 0;
                  }),
                ),
            ],
            Expanded(child: LayoutBuilder(builder: (context, constraints) {
              final grid = responsivePosterGridDelegate(context,
                  constraints.maxWidth - _gridPadding.horizontal, 2 / 3, 48,
                  mobileColumns: isDesktop ? null : mobilePosterColumns);
              final size =
                  _basePageSize ~/ grid.crossAxisCount * grid.crossAxisCount;
              return _body(
                  sources,
                  searchable,
                  (
                    keyword: _keyword,
                    sourceKey: widget.sourceKey ?? selectedKey,
                    tag: tag,
                  ),
                  grid,
                  size);
            })),
          ],
        ),
      ),
    );
  }

  Widget _body(
      AsyncValue<List<ComicSource>> sources,
      List<ComicSource> searchable,
      ComicSearchQuery query,
      SliverGridDelegateWithFixedCrossAxisCount grid,
      int size) {
    if (query.tag == null && _keyword.isEmpty) {
      return const EmptyState(icon: Icons.search_rounded, message: '输入关键词搜索漫画');
    }
    if (sources.isLoading && !sources.hasValue) {
      return ShimmerLoader.grid(grid: grid, padding: _gridPadding);
    }
    if (sources.hasError && !sources.hasValue) {
      return LoadFailure(
        error: sources.error!,
        fallbackMessage: '漫画源加载失败',
        onRetry: () => ref.invalidate(allComicSourcesProvider),
      );
    }
    if (query.tag == null && searchable.isEmpty) {
      return const EmptyState(
          icon: Icons.extension_off_rounded, message: '没有可搜索的漫画源');
    }

    final page = _anchor ~/ size;
    final start = page * size;
    final provider =
        comicSearchPageProvider((query: query, start: start, size: size));
    final async = ref.watch(provider);
    final data = async.valueOrNull;
    final names = {for (final source in searchable) source.key: source.name};
    final failed = data?.failedSources ?? const <ComicSearchFailure>[];
    final single = failed.length == 1 ? failed.single : null;
    final failureMessage =
        single == null ? '漫画源搜索失败' : '${single.source.name} 搜索失败';
    void retry() => ref.invalidate(provider);

    return Column(
      children: [
        Expanded(
          child: async.when(
            loading: () =>
                ShimmerLoader.grid(grid: grid, padding: _gridPadding),
            error: (error, _) => LoadFailure(
              error: error,
              fallbackMessage: failureMessage,
              onRetry: retry,
            ),
            data: (data) {
              if (data.results.isEmpty && failed.isNotEmpty) {
                return ComicLoadFailure(
                  source: single?.source,
                  error: single?.error ?? StateError(failureMessage),
                  fallbackMessage: failureMessage,
                  onRetry: retry,
                );
              }
              if (data.results.isEmpty) {
                return const EmptyState(
                    icon: Icons.search_off_rounded, message: '没有找到漫画');
              }
              return GridView.builder(
                key: ValueKey((query, start)),
                padding: _gridPadding,
                gridDelegate: grid,
                itemCount: data.results.length,
                itemBuilder: (context, index) {
                  final result = data.results[index];
                  final comic = result.comic;
                  return ComicCard(
                    title: comic.title,
                    cover: comic.cover,
                    sourceLabel: query.sourceKey == null
                        ? names[result.sourceKey]
                        : null,
                    heroTag: 'comic_${result.sourceKey}_${comic.id}',
                    onTap: () => Navigator.push(
                      context,
                      smoothRoute(ComicDetailPage(
                        sourceKey: result.sourceKey,
                        comicId: comic.id,
                        title: comic.title,
                        cover: comic.cover,
                      )),
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (failed.isNotEmpty && data!.results.isNotEmpty)
          TextButton(
              onPressed: async.isLoading ? null : retry,
              child: Text(
                failed.length == 1 ? '$failureMessage，重试' : '部分漫画源搜索失败，重试',
              )),
        if (page > 0 || (data?.results.isNotEmpty ?? false))
          PagerBar(
            label: '第 ${page + 1} 页',
            onPrevious:
                page > 0 ? () => setState(() => _anchor = start - size) : null,
            onNext: !async.isLoading && (data?.hasNext ?? false)
                ? () => setState(() => _anchor = start + size)
                : null,
          ),
      ],
    );
  }
}
