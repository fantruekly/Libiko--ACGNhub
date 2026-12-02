import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/work.dart';
import '../../core/widgets/adaptive_grid.dart';
import '../../core/widgets/work_card.dart';
import '../../core/widgets/shimmer_loader.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/load_failure.dart';
import '../../core/widgets/slow_load_notice.dart';
import '../../core/widgets/smooth_route.dart';
import '../../core/widgets/search_toolbar.dart';
import 'anime_providers.dart';
import 'anime_detail_page.dart';

class AnimeSearchPage extends ConsumerStatefulWidget {
  final String? initialKeyword;
  final String? tag;
  final String? tagSourceId;

  const AnimeSearchPage({super.key, this.initialKeyword})
      : tag = null,
        tagSourceId = null;

  const AnimeSearchPage.byTag(
      {super.key, required String this.tag, required String this.tagSourceId})
      : initialKeyword = null;

  @override
  ConsumerState<AnimeSearchPage> createState() => _AnimeSearchPageState();
}

class _AnimeSearchPageState extends ConsumerState<AnimeSearchPage> {
  final _ctrl = TextEditingController();
  final _tagScroll = ScrollController();
  List<Work> _results = [];
  bool _loading = false;
  Object? _error;
  bool _hasSearched = false;
  int _searchGeneration = 0;
  int _tagPage = 1;
  bool _hasMoreTags = false;
  bool _loadingMoreTags = false;
  bool _tagPageFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.tag != null) _tagScroll.addListener(_maybeLoadMoreTags);
    _ctrl.text = widget.initialKeyword ?? '';
    if (widget.initialKeyword != null || widget.tag != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search();
      });
    }
  }

  Future<void> _search() async {
    final tag = widget.tag;
    final k = (tag ?? _ctrl.text).trim();
    if (k.isEmpty) return;
    final generation = ++_searchGeneration;
    setState(() {
      _loading = true;
      _error = null;
      _hasSearched = true;
      _tagPage = 1;
      _hasMoreTags = false;
      _loadingMoreTags = false;
      _tagPageFailed = false;
    });
    try {
      final metadata = ref.read(metadataServiceProvider);
      final tagPage = tag == null
          ? null
          : await metadata.searchByTag(k, sourceId: widget.tagSourceId!);
      final results = tagPage?.works ?? await metadata.search(k);
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _results = results;
        _hasMoreTags = tagPage?.hasNextPage ?? false;
        _loading = false;
      });
      _checkTagScrollAfterLayout();
    } catch (e) {
      if (mounted && generation == _searchGeneration) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _checkTagScrollAfterLayout() {
    if (widget.tag != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeLoadMoreTags();
      });
    }
  }

  void _maybeLoadMoreTags() {
    if (!_tagPageFailed &&
        _tagScroll.hasClients &&
        _tagScroll.position.hasContentDimensions &&
        _tagScroll.position.extentAfter < 350) {
      _loadMoreTags();
    }
  }

  Future<void> _loadMoreTags() async {
    if (_loading || !_hasMoreTags || _loadingMoreTags) return;
    final generation = _searchGeneration;
    final next = _tagPage + 1;
    setState(() {
      _loadingMoreTags = true;
      _tagPageFailed = false;
    });
    try {
      final result = await ref.read(metadataServiceProvider).searchByTag(
          widget.tag!.trim(),
          sourceId: widget.tagSourceId!,
          page: next);
      if (!mounted || generation != _searchGeneration) return;
      final identities = {
        for (final work in _results) (work.sourceId, work.id),
      };
      final newWorks = result.works
          .where((work) => identities.add((work.sourceId, work.id)))
          .toList();
      setState(() {
        _results = [..._results, ...newWorks];
        _tagPage = next;
        _hasMoreTags = result.hasNextPage;
        _loadingMoreTags = false;
      });
      _checkTagScrollAfterLayout();
    } catch (_) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _loadingMoreTags = false;
        _tagPageFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _tagScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = widget.tag;
    return Scaffold(
      appBar: tag == null
          ? null
          : AppBar(title: Text('标签 · $tag', overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: Column(
          children: [
            if (tag == null) _searchBar(),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _searchBar() => SearchToolbar(
        controller: _ctrl,
        hintText: '搜索动漫...',
        autofocus: widget.initialKeyword == null,
        onSearch: _search,
      );
  Widget _body() {
    final tag = widget.tag;
    if (_loading || (tag != null && !_hasSearched)) {
      return ShimmerLoader(
        builder: (_, itemBuilder) =>
            _resultGrid(12, itemBuilder, loading: true),
      );
    }
    if (_error != null) {
      return LoadFailure(
          error: _error!,
          fallbackMessage: tag == null ? '搜索失败' : '标签结果加载失败',
          onRetry: _search);
    }
    if (!_hasSearched) {
      return const EmptyState(icon: Icons.search_rounded, message: '输入关键词搜索动漫');
    }
    if (_hasSearched && _results.isEmpty) {
      return EmptyState(
          icon: Icons.search_off_rounded,
          message: tag == null
              ? '未找到「${_ctrl.text}」相关动漫，换个关键词试试'
              : '没有找到带「$tag」标签的动漫');
    }

    return SlowLoadNotice(
      pending: _loadingMoreTags,
      child: _resultGrid(_results.length, _resultCard),
    );
  }

  Widget _resultGrid(int count, IndexedWidgetBuilder itemBuilder,
      {bool loading = false}) {
    const padding = EdgeInsets.all(16);
    if (widget.tag == null) {
      return AdaptiveGridView(
        responsiveColumns: true,
        itemCount: count,
        mobileColumns: mobilePosterColumns,
        padding: padding,
        itemBuilder: itemBuilder,
      );
    }
    return CustomScrollView(
      controller: _tagScroll,
      slivers: [
        SliverAdaptiveGrid(
          responsiveColumns: true,
          itemCount: count,
          mobileColumns: mobilePosterColumns,
          padding: padding,
          itemBuilder: itemBuilder,
        ),
        if (!loading)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Center(
                child: _tagPageFailed
                    ? TextButton(
                        onPressed: _loadMoreTags,
                        child: const Text('加载下一页失败，点此重试'))
                    : _loadingMoreTags
                        ? const CircularProgressIndicator()
                        : !_hasMoreTags
                            ? const Text('已显示全部结果')
                            : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _resultCard(BuildContext context, int index) {
    final work = _results[index];
    return WorkCard(
      work: work,
      onTap: () =>
          Navigator.push(context, smoothRoute(AnimeDetailPage(work: work))),
    );
  }
}
