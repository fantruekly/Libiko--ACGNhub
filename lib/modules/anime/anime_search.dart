import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/work.dart';
import '../../core/widgets/adaptive_grid.dart';
import '../../core/widgets/work_card.dart';
import '../../core/widgets/shimmer_loader.dart';
import '../../core/widgets/empty_state.dart';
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
  List<Work> _results = [];
  bool _loading = false;
  String? _error;
  bool _hasSearched = false;
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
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
    });
    try {
      final metadata = ref.read(metadataServiceProvider);
      final results = tag == null
          ? await metadata.search(k)
          : await metadata.searchByTag(k, sourceId: widget.tagSourceId!);
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (e) {
      if (mounted && generation == _searchGeneration) {
        setState(() {
          _error = tag == null ? e.toString() : '标签结果加载失败，请重试';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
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
      return const ShimmerLoader(mobileTitleExtent: 44);
    }
    if (_error != null) {
      return EmptyState(
          icon: Icons.error_outline_rounded,
          message: _error!,
          actionLabel: '重试',
          onAction: _search);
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

    return Column(children: [
      SearchResultSummary(count: _results.length),
      Expanded(
          child: AdaptiveGridView(
        responsiveColumns: true,
        itemCount: _results.length,
        mobileColumns: mobilePosterColumns,
        desktopColumns: 5,
        padding: const EdgeInsets.all(16),
        itemBuilder: (context, index) => WorkCard(
          work: _results[index],
          onTap: () => Navigator.push(
              context, smoothRoute(AnimeDetailPage(work: _results[index]))),
        ),
      )),
    ]);
  }
}
