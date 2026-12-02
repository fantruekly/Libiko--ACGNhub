import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libiko/core/comic/comic_source.dart';
import 'package:libiko/core/comic/explore_result.dart';
import 'package:libiko/core/comic/models.dart';
import 'package:libiko/modules/comic/comic_providers.dart';

const _eh =
    ComicSource(name: 'E-Hentai', key: 'eh', version: '1', canSearch: true);
const _other =
    ComicSource(name: '其他源', key: 'other', version: '1', canSearch: true);

class _FakeManager extends ComicSourceManager {
  final requests = <(String, String, int, String?)>[];
  final resolvedTags = <(String, ComicTag)>[];
  final categories = <(String, String?, String?, int)>[];
  List<String>? categoryOptions;
  bool failNext = false;
  bool useCategory = false;

  @override
  Future<
      ({
        String keyword,
        bool category,
        String? categoryParam,
        List<String> options
      })> resolveTag(ComicSource source, ComicTag tag) async {
    resolvedTags.add((source.key, tag));
    return (
      keyword: '${tag.namespace}:${tag.label}',
      category: useCategory,
      categoryParam: useCategory ? 'genre' : null,
      options: useCategory ? const ['jp', 'all'] : const <String>[],
    );
  }

  @override
  Future<ExplorePage> category(ComicSource source, int page,
      {String? category, String? param, List<String>? options}) async {
    categories.add((source.key, category, param, page));
    categoryOptions = options;
    return const ExplorePage(
        comics: [Comic(id: '1', title: '分类漫画')], maxPage: 1);
  }

  @override
  Future<ExplorePage> searchPage(ComicSource source, String keyword,
      {int page = 1, String? cursor, List<String> options = const []}) async {
    requests.add((source.key, keyword, page, cursor));
    if (failNext) {
      failNext = false;
      throw StateError('retry');
    }
    return cursor == null
        ? const ExplorePage(
            comics: [Comic(id: '1', title: '一'), Comic(id: '2', title: '二')],
            next: 'cursor2')
        : const ExplorePage(
            comics: [Comic(id: '2', title: '二'), Comic(id: '3', title: '三')]);
  }
}

void main() {
  const tag = (label: 'full color', namespace: 'other', value: null);
  const query = (keyword: '', sourceKey: 'eh', tag: tag);

  late ProviderContainer container;
  late _FakeManager manager;
  setUp(() {
    manager = _FakeManager();
    container = ProviderContainer(overrides: [
      comicSourceManagerProvider.overrideWithValue(manager),
      comicSourcesProvider.overrideWith((ref) async => [_eh, _other]),
    ]);
    addTearDown(container.dispose);
  });

  test('uses the tag namespace and cursor only on the owning source', () async {
    final first = comicSearchPageProvider((query: query, start: 0, size: 2));
    final second = comicSearchPageProvider((query: query, start: 2, size: 2));
    final keepSession = container.listen(first, (_, __) {});
    addTearDown(keepSession.close);

    final page1 = await container.read(first.future);
    expect(page1.results.map((result) => result.comic.id), ['1', '2']);
    expect(page1.hasNext, isTrue);
    final page2 = await container.read(second.future);
    expect(page2.results.single.comic.id, '3');
    expect(page2.results.single.sourceKey, 'eh');
    expect(page2.hasNext, isFalse);
    expect(manager.resolvedTags, [('eh', tag)]);
    expect(manager.requests, [
      ('eh', 'other:full color', 1, null),
      ('eh', 'other:full color', 2, 'cursor2'),
    ]);
  });

  test('tag category action uses the same source category endpoint', () async {
    manager.useCategory = true;
    final data = await container.read(
        comicSearchPageProvider((query: query, start: 0, size: 2)).future);
    expect(data.results.single.comic.title, '分类漫画');
    expect(manager.categories, [('eh', 'other:full color', 'genre', 1)]);
    expect(manager.categoryOptions, ['jp', 'all']);
    expect(manager.requests, isEmpty);
  });

  test('failed upstream request can be retried', () async {
    manager.failNext = true;
    final provider = comicSearchPageProvider((query: query, start: 0, size: 2));
    final keepSession = container.listen(provider, (_, __) {});
    addTearDown(keepSession.close);
    expect((await container.read(provider.future)).failedSources.single.source,
        _eh);
    container.invalidate(provider);
    final recovered = await container.read(provider.future);
    expect(recovered.failedSources, isEmpty);
    expect(recovered.results, hasLength(2));
  });
}
