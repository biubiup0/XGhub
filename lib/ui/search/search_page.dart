import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_language.dart';
import '../../content_translation.dart';
import '../../core_bridge.dart';
import '../../drama_feed.dart';
import '../../drama_series.dart';
import '../../local_store.dart';
import '../../models.dart';
import '../../source_catalog.dart';
import '../app_scope.dart';
import '../detail/detail_page.dart';
import '../theme/motion.dart';
import '../widgets/category_tabs.dart';
import '../widgets/choice_panel.dart';
import '../widgets/drama_grid.dart';
import '../widgets/follow_button.dart';
import '../widgets/focus_ring.dart';
import '../widgets/motion/motion_widgets.dart';
import '../widgets/search_field.dart';
import '../widgets/status_view.dart';

enum _SearchScope { current, all }

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.store,
    required this.source,
    this.query = '',
  });
  final LocalStore store;
  final SourceSite source;
  final String query;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final _controller = TextEditingController(text: widget.query);
  final _focus = FocusNode();
  late final _translationListenable = Listenable.merge([
    contentTranslation.active,
    contentTranslation.revision,
  ]);
  late final List<CatalogCategory> _categories =
      widget.source.searchCategories.isEmpty
      ? const []
      : [CatalogCategory.all, ...widget.source.searchCategories];
  late AppRepository _repository;
  late SourceCatalog _catalog;
  DramaFeed? _results;
  String _submitted = '';
  String _category = CatalogCategory.all.id;
  List<String> _suggestions = const [];
  Timer? _debounce;
  int _suggestion = 0;
  final _shownSuggestions = <Object>{};
  bool _ready = false;
  var _scope = _SearchScope.current;
  var _globalLoading = false;
  var _globalGeneration = 0;
  var _globalResults = const <_GlobalSearchGroup>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _repository = AppScope.of(context).repository;
    _catalog = SourceCatalog(_repository, widget.source);
    if (widget.query.trim().isNotEmpty) _submit(widget.query);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _suggestion++;
    _globalGeneration++;
    unawaited(_repository.cancelSuggestions());
    _results?.dispose();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _forget(String query) {
    unawaited(HapticFeedback.selectionClick());
    unawaited(widget.store.forgetSearch(query).catchError((Object _) {}));
  }

  void _loadResults(String query, String category) {
    _results?.dispose();
    final results = _results = DramaFeed(
      load: (page, _) => _catalog.search(query, page: page, category: category),
    )..addListener(() => setState(() {}));
    unawaited(results.reload());
  }

  void _loadGlobalResults(String query) {
    final generation = ++_globalGeneration;
    final sites = widget.store.sources;
    _results?.dispose();
    _results = null;
    setState(() {
      _globalLoading = true;
      _globalResults = const [];
    });
    if (sites.isEmpty) {
      setState(() => _globalLoading = false);
      return;
    }
    unawaited(() async {
      final results = await Future.wait<_GlobalSearchGroup>([
        for (final site in sites)
          () async {
            try {
              final page = await SourceCatalog(_repository, site).search(query);
              return _GlobalSearchGroup(site, items: page.items);
            } catch (failure) {
              return _GlobalSearchGroup(site, error: '$failure');
            }
          }(),
      ]);
      if (!mounted || generation != _globalGeneration) return;
      setState(() {
        _globalLoading = false;
        _globalResults = List.unmodifiable(results);
      });
    }());
  }

  Future<void> _chooseScope(BuildContext context) async {
    final choice = await showChoicePanel<_SearchScope>(
      context: context,
      title: tr('搜索范围'),
      options: [
        ChoiceOption(_SearchScope.current, tr('本站搜索')),
        ChoiceOption(_SearchScope.all, tr('全站搜索')),
      ],
      selected: _scope,
      grid: const ChoiceGrid(
        phone: 2,
        wide: 2,
        television: 2,
        wideWidth: 360,
        televisionWidth: 320,
      ),
    );
    if (!mounted || choice == null || choice == _scope) return;
    final query = _controller.text.trim();
    _globalGeneration++;
    _results?.dispose();
    _results = null;
    setState(() {
      _scope = choice;
      _category = CatalogCategory.all.id;
      _suggestions = const [];
      _submitted = '';
      _globalLoading = false;
      _globalResults = const [];
    });
    if (query.isNotEmpty) _submit(query);
  }

  void _submit(String text) {
    final query = text.trim();
    if (query.isEmpty) return;
    _controller.text = query;
    _focus.unfocus();
    _debounce?.cancel();
    _suggestion++;
    unawaited(
      widget.store
          .rememberSearch(query, source: widget.source.id)
          .catchError((Object _) {}),
    );
    if (_scope == _SearchScope.all) {
      setState(() {
        _submitted = query;
        _suggestions = const [];
      });
      _loadGlobalResults(query);
    } else {
      _loadResults(query, _category);
      setState(() {
        _submitted = query;
        _suggestions = const [];
      });
    }
  }

  void _selectCategory(String id) {
    if (id == _category) return;
    _category = id;
    if (_submitted.isNotEmpty) {
      _loadResults(_submitted, id);
    }
    setState(() {});
  }

  String _categoryName(CatalogCategory tab) =>
      tab.id == CatalogCategory.all.id ? tr(tab.name) : tab.name;

  String _categoryLabel(CatalogCategory tab) {
    final name = _categoryName(tab);
    final english = contentTranslation.active.value
        ? contentTranslation.lookup(name)
        : null;
    return english == null ? name : '$name · $english';
  }

  Widget? _categoryTabs(BuildContext context) {
    if (_categories.isEmpty) return null;
    final form = AppScope.formFactorOf(context);
    final inset = switch (form) {
      FormFactor.phone => 0.0,
      FormFactor.pad || FormFactor.window => 24.0,
      FormFactor.television => televisionInset,
    };
    return ListenableBuilder(
      listenable: _translationListenable,
      builder: (context, _) => Padding(
        padding: EdgeInsets.symmetric(horizontal: inset),
        child: CategoryTabs<String>(
          options: [
            for (final tab in _categories)
              ChoiceOption(tab.id, _categoryLabel(tab)),
          ],
          selected: _category,
          onSelected: _selectCategory,
        ),
      ),
    );
  }

  void _changed(String text) {
    _debounce?.cancel();
    final query = text.trim();
    final generation = ++_suggestion;
    if (_scope == _SearchScope.all ||
        !widget.source.searchSuggestions ||
        query.isEmpty) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final items = await _repository.suggestions(widget.source.id, query);
        if (mounted && generation == _suggestion) {
          setState(() => _suggestions = items);
        }
      } catch (_) {}
    });
  }

  void _open(Drama drama, {bool hideSeasonChooser = false}) => openDramaDetail(
    context,
    widget.store,
    drama,
    hideSeasonChooser: hideSeasonChooser,
  );

  @override
  Widget build(BuildContext context) {
    final field = SearchField(
      hint: _scope == _SearchScope.all
          ? tr('在全部站源中搜索 - 点击搜索图标可切换搜索范围')
          : tr('在 {0} 中搜索 - 点击搜索图标可切换搜索范围', [widget.source.name]),
      controller: _controller,
      focusNode: _focus,
      autofocus: widget.query.isEmpty,
      onChanged: _changed,
      onSubmitted: _submit,
      onPrefixTap: () => _chooseScope(context),
      letterKeyboard: widget.store.televisionKeyboard,
      matches: widget.source.searchSuggestions
          ? (query) => _repository.suggestions(widget.source.id, query)
          : null,
    );
    final tabs = _scope == _SearchScope.all ? null : _categoryTabs(context);
    if (AppScope.of(context).television) {
      return Scaffold(
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                televisionInset,
                27,
                televisionInset,
                0,
              ),
              child: field,
            ),
            if (tabs != null) ...[const SizedBox(height: 8), tabs],
            Expanded(child: FadeSwitcher(child: _body(context))),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(padding: const EdgeInsets.only(right: 16), child: field),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: tabs == null
            ? FadeSwitcher(child: _body(context))
            : Column(
                children: [
                  tabs,
                  Expanded(child: FadeSwitcher(child: _body(context))),
                ],
              ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final television = AppScope.of(context).television;
    if (_suggestions.isNotEmpty && _controller.text.trim() != _submitted) {
      return ListView(
        dragStartBehavior: AppScope.dragStartOf(context),
        key: const ValueKey('suggest'),
        padding: television
            ? const EdgeInsets.fromLTRB(televisionInset, 8, televisionInset, 27)
            : const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final (index, item) in _suggestions.indexed)
            EnterOnce(
              key: ValueKey(index),
              id: item,
              played: _shownSuggestions,
              index: index,
              child: TileFocus(
                builder: (focusNode) => ListTile(
                  focusNode: focusNode,
                  leading: const Icon(Icons.search_rounded),
                  title: Text(item),
                  onTap: () => _submit(item),
                ),
              ),
            ),
        ],
      );
    }
    if (_scope == _SearchScope.all) return _allSourcesBody(context);
    final results = _results;
    if (results == null) {
      return KeyedSubtree(
        key: const ValueKey('recent'),
        child: _recent(context),
      );
    }
    if (results.items.isEmpty) {
      if (results.loading) {
        return StatusView.loading(key: ValueKey('loading'), title: tr('正在搜索'));
      }
      if (results.error.isNotEmpty) {
        return StatusView(
          key: const ValueKey('error'),
          title: tr('搜索失败'),
          message: results.error,
          icon: Icons.cloud_off_rounded,
          action: tr('重试'),
          onAction: () => results.reload(),
        );
      }
      return StatusView(
        key: const ValueKey('empty'),
        title: tr('没有找到「{0}」', [_submitted]),
        message: tr('换个关键词试试'),
        icon: Icons.search_off_rounded,
      );
    }
    final inset = television
        ? televisionInset
        : AppScope.formFactorOf(context) == FormFactor.phone
        ? 16.0
        : 24.0;
    final series = groupDramaSeries(results.items);
    final seriesById = {for (final group in series) group.drama.id: group};
    return ListenableBuilder(
      key: ValueKey(('results', _submitted, _category)),
      listenable: widget.store,
      builder: (context, _) => AutoLoadMore(
        feed: results,
        child: CustomScrollView(
          dragStartBehavior: AppScope.dragStartOf(context),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                inset,
                television ? 16 : 8,
                inset,
                0,
              ),
              sliver: DramaSliverGrid(
                items: [for (final group in series) group.drama],
                watchedOf: (drama) {
                  final group = seriesById[drama.id];
                  if (group == null) {
                    return widget.store.watched(drama.id) != null;
                  }
                  return group.members.any(
                    (member) => widget.store.watched(member.id) != null,
                  );
                },
                autofocus: television,
                cornerBadgeOf: (drama) =>
                    (seriesById[drama.id]?.seasons.isNotEmpty ?? false)
                    ? tr('合并')
                    : null,
                onOpen: (drama) {
                  final group = seriesById[drama.id];
                  if (group != null && group.seasons.isNotEmpty) {
                    unawaited(
                      _chooseSeries(group.title, [
                        for (final season in group.seasons)
                          _SeriesChoice(season.drama, season.drama.title),
                      ]),
                    );
                  } else {
                    _open(drama);
                  }
                },
                onMore: (drama) => quickFollow(context, widget.store, drama),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                inset,
                8,
                inset,
                television ? 27 : 16,
              ),
              sliver: SliverToBoxAdapter(child: FeedFooter(feed: results)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _allSourcesBody(BuildContext context) {
    final television = AppScope.of(context).television;
    if (_submitted.isEmpty) return _recent(context);
    if (_globalLoading && _globalResults.isEmpty) {
      return StatusView.loading(
        key: const ValueKey('global-loading'),
        title: tr('正在搜索全站'),
      );
    }
    if (_globalResults.isEmpty) {
      return StatusView(
        key: const ValueKey('global-empty'),
        title: tr('这个用户没有可切换的站源'),
        message: tr('请先在站源设置中启用站源'),
        icon: Icons.search_off_rounded,
      );
    }
    final total = _globalResults.fold<int>(
      0,
      (sum, group) => sum + group.items.length,
    );
    if (total == 0 && _globalResults.every((group) => group.error.isEmpty)) {
      return StatusView(
        key: const ValueKey('global-empty'),
        title: tr('没有找到「{0}」', [_submitted]),
        message: tr('已在 {0} 个站源中搜索', [_globalResults.length]),
        icon: Icons.search_off_rounded,
      );
    }
    final inset = television
        ? televisionInset
        : AppScope.formFactorOf(context) == FormFactor.phone
        ? 16.0
        : 24.0;
    return ListenableBuilder(
      key: ValueKey(('global-results', _submitted, _globalResults.length)),
      listenable: widget.store,
      builder: (context, _) {
        final buckets = <String, _GlobalSeriesBucket>{};
        for (final source in _globalResults) {
          for (final group in groupDramaSeries(source.items)) {
            final bucket = buckets.putIfAbsent(
              group.key,
              () => _GlobalSeriesBucket(group.title),
            );
            bucket.variants.add(_GlobalSeriesVariant(source.site.name, group));
          }
        }
        final series = <_GlobalSeries>[];
        for (final bucket in buckets.values) {
          final merged =
              bucket.variants.length > 1 ||
              bucket.variants.any(
                (variant) => variant.group.seasons.isNotEmpty,
              );
          final lead = bucket.variants.first.group.drama;
          series.add(
            _GlobalSeries(
              drama: merged ? lead.copyWith(title: bucket.title) : lead,
              variants: List.unmodifiable(bucket.variants),
            ),
          );
        }
        final byId = {for (final item in series) item.drama.id: item};
        return CustomScrollView(
          dragStartBehavior: AppScope.dragStartOf(context),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                inset,
                television ? 16 : 8,
                inset,
                4,
              ),
              sliver: SliverToBoxAdapter(
                child: Text(
                  tr('已搜索 {0} 个站源 · 找到 {1} 个结果', [
                    _globalResults.length,
                    total,
                  ]),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            for (final source in _globalResults)
              if (source.error.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 12, inset, 0),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      tr('{0}：{1}', [source.site.name, source.error]),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
            if (series.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 10, inset, 0),
                sliver: DramaSliverGrid(
                  items: [for (final item in series) item.drama],
                  watchedOf: (drama) {
                    final entry = byId[drama.id];
                    if (entry == null) {
                      return widget.store.watched(drama.id) != null;
                    }
                    return entry.variants.any(
                      (variant) => variant.group.members.any(
                        (member) => widget.store.watched(member.id) != null,
                      ),
                    );
                  },
                  autofocus: television,
                  cornerBadgeOf: (drama) =>
                      byId[drama.id]?.merged == true ? tr('合并') : null,
                  onOpen: (drama) {
                    final entry = byId[drama.id];
                    if (entry != null) {
                      unawaited(_openGlobalSeries(context, entry));
                    }
                  },
                  onMore: (drama) => quickFollow(context, widget.store, drama),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                inset,
                8,
                inset,
                television ? 27 : 16,
              ),
              sliver: const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openGlobalSeries(
    BuildContext context,
    _GlobalSeries series,
  ) async {
    if (!series.merged) {
      _open(series.drama);
      return;
    }
    final multipleSources = series.variants.length > 1;
    final choices = <_SeriesChoice>[];
    for (final variant in series.variants) {
      final group = variant.group;
      final dramas = group.seasons.isNotEmpty
          ? [for (final season in group.seasons) season.drama]
          : [group.drama];
      for (final drama in dramas) {
        choices.add(
          _SeriesChoice(
            drama,
            multipleSources
                ? '${variant.sourceName} · ${drama.title}'
                : drama.title,
          ),
        );
      }
    }
    await _chooseSeries(series.drama.title, choices);
  }

  Future<void> _chooseSeries(String title, List<_SeriesChoice> choices) async {
    if (choices.isEmpty) return;
    if (choices.length == 1) {
      _open(choices.single.drama, hideSeasonChooser: true);
      return;
    }
    final choice = await showChoicePanel<_SeriesChoice>(
      context: context,
      title: title,
      options: [for (final item in choices) ChoiceOption(item, item.label)],
      selected: null,
      grid: const ChoiceGrid(
        phone: 1,
        wide: 1,
        television: 1,
        wideWidth: 420,
        televisionWidth: 400,
      ),
    );
    if (!mounted || choice == null) return;
    _open(choice.drama, hideSeasonChooser: true);
  }

  Widget _recent(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final recent = widget.store.recentSearches;
      return FadeSwitcher(child: _recentContent(context, recent));
    },
  );

  Widget _recentContent(BuildContext context, List<String> recent) {
    if (recent.isEmpty) {
      return StatusView(
        key: const ValueKey('empty'),
        title: _scope == _SearchScope.all
            ? tr('全站搜索')
            : tr('在 {0} 中搜索', [widget.source.name]),
        message: tr('输入剧名或关键词'),
        icon: Icons.search_rounded,
      );
    }
    final theme = Theme.of(context);
    return ListView(
      dragStartBehavior: AppScope.dragStartOf(context),
      key: const ValueKey('recent'),
      padding: AppScope.of(context).television
          ? const EdgeInsets.fromLTRB(televisionInset, 8, televisionInset, 27)
          : const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('最近搜索'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FocusRing(
              radius: 999,
              child: TextButton(
                onPressed: () => widget.store.clearRecentSearches().catchError(
                  (Object _) {},
                ),
                child: Text(tr('清空')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: Motion.of(context, Motion.medium),
          curve: Motion.enter,
          alignment: Alignment.topLeft,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final query in recent)
                FocusRing(
                  radius: 8,
                  child: GestureDetector(
                    onLongPress: () => _forget(query),
                    onSecondaryTap: () => _forget(query),
                    child: ActionChip(
                      avatar: const Icon(Icons.history_rounded, size: 16),
                      label: Text(query),
                      onPressed: () => _submit(query),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlobalSearchGroup {
  const _GlobalSearchGroup(this.site, {this.items = const [], this.error = ''});
  final SourceSite site;
  final List<Drama> items;
  final String error;
}

class _GlobalSeriesBucket {
  _GlobalSeriesBucket(this.title);
  final String title;
  final variants = <_GlobalSeriesVariant>[];
}

class _GlobalSeriesVariant {
  const _GlobalSeriesVariant(this.sourceName, this.group);
  final String sourceName;
  final DramaSeriesGroup group;
}

class _GlobalSeries {
  const _GlobalSeries({required this.drama, required this.variants});
  final Drama drama;
  final List<_GlobalSeriesVariant> variants;

  bool get merged =>
      variants.length > 1 ||
      variants.any((variant) => variant.group.seasons.isNotEmpty);
}

class _SeriesChoice {
  const _SeriesChoice(this.drama, this.label);
  final Drama drama;
  final String label;
}
