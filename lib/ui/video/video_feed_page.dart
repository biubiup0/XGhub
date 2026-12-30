import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app_language.dart';
import '../../core_bridge.dart';
import '../../drama_feed.dart';
import '../../follow_state.dart';
import '../../local_store.dart';
import '../../models.dart';
import '../../search_ranking.dart';
import '../../source_catalog.dart';
import '../app_scope.dart';
import '../detail/detail_page.dart';
import '../player/mini_player.dart';
import '../player/paused_mark.dart';
import '../player/playback_handle.dart';
import '../player/player_video.dart';
import '../player/swipe_controls.dart';
import '../shell/app_shell.dart';
import '../widgets/cover_image.dart';
import 'video_search_sheet.dart';

/// Full-screen, vertically swiped video recommendations.
class VideoFeedPage extends StatefulWidget {
  const VideoFeedPage({super.key, required this.store});
  final LocalStore store;

  @override
  State<VideoFeedPage> createState() => _VideoFeedPageState();
}

class _VideoFeedPageState extends State<VideoFeedPage>
    with WidgetsBindingObserver {
  final _pages = PageController();
  final _details = <String, DramaDetail>{};
  AppRepository? _repository;
  DramaFeed? _feed;
  String _sourceId = '';
  String _searchQuery = '';
  int _epoch = -1;
  int _index = 0;
  int _generation = 0;
  bool _active = false;
  bool _loading = false;
  String? _openingId;
  String _openedId = '';
  String? _loadError;
  Drama? _detailDrama;
  PlaybackHandle? _handle;
  bool _controlsVisible = true;
  bool _systemUiImmersive = false;
  ValueNotifier<bool>? _immersive;
  PlaybackHandle? _preloaded;
  String _preloadedId = '';
  String _preloadTargetId = '';
  int _preloadGeneration = 0;
  Timer? _preloadTimer;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  bool _videoStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_storeChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _immersive = ShellBars.immersiveOf(context);
    final repository = AppScope.of(context).repository;
    if (!identical(repository, _repository) ||
        widget.store.source != _sourceId ||
        widget.store.profileEpoch != _epoch) {
      _syncSource(repository);
    }
    final active =
        TickerMode.valuesOf(context).enabled && ShellForeground.of(context);
    if (active != _active) {
      _active = active;
      if (active) {
        _handle?.session.setForeground(
          playerVisible(WidgetsBinding.instance.lifecycleState),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_active) return;
          unawaited(_ensurePlayback());
          _maybePreloadNext();
        });
      } else {
        _generation++;
        _openingId = null;
        _loading = false;
        _cancelPreload();
        _handle?.session.setForeground(false);
        if (!_controlsVisible || _systemUiImmersive) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _resetControlsAfterLeave();
          });
        }
      }
    }
  }

  void _resetControlsAfterLeave() {
    if (!mounted || _active) return;
    final immersive = _immersive;
    if (immersive != null && immersive.value) immersive.value = false;
    if (_systemUiImmersive) {
      _systemUiImmersive = false;
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    if (!_controlsVisible) setState(() => _controlsVisible = true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    _handle?.session.setForeground(_active && playerVisible(state));
    if (_active && playerVisible(state) && _handle == null) {
      unawaited(_ensurePlayback());
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_storeChanged);
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    _cancelPreload();
    _dropHandle();
    _feed?.removeListener(_feedChanged);
    _feed?.dispose();
    _pages.dispose();
    if (_systemUiImmersive) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    super.dispose();
  }

  void _storeChanged() {
    if (!mounted) return;
    if (widget.store.source == _sourceId &&
        widget.store.profileEpoch == _epoch) {
      return;
    }
    setState(() => _syncSource(_repository));
  }

  void _syncSource(AppRepository? repository) {
    final previousSource = _sourceId;
    _generation++;
    _openingId = null;
    _cancelPreload();
    _dropHandle();
    _feed?.removeListener(_feedChanged);
    _feed?.dispose();
    _feed = null;
    _index = 0;
    _loading = false;
    _loadError = null;
    _detailDrama = null;
    _searchQuery = '';
    _epoch = widget.store.profileEpoch;
    _sourceId = widget.store.source;
    if (previousSource != _sourceId && _pages.hasClients) {
      _pages.jumpToPage(0);
    }
    if (repository == null) return;
    _repository = repository;
    if (!widget.store.canBrowse || _sourceId.isEmpty) return;
    _installFeed(
      _recommendationFeed(repository),
      searchQuery: '',
      resetPage: false,
    );
  }

  DramaFeed _recommendationFeed(AppRepository repository) {
    final catalog = SourceCatalog(repository, SourceSite.byId(_sourceId));
    final random = math.Random();
    CatalogPage ordered(CatalogPage page) {
      final items = List<Drama>.of(page.items)..shuffle(random);
      final watched = {
        for (final entry in widget.store.history) entry.drama.id,
      };
      final unseen = <Drama>[];
      final seen = <Drama>[];
      for (final drama in items) {
        (watched.contains(drama.id) ? seen : unseen).add(drama);
      }
      return CatalogPage(
        [...unseen, ...seen],
        hasMore: page.hasMore,
        warning: page.warning,
        page: page.page,
        fresh: page.fresh,
      );
    }

    return DramaFeed(
      cached: () async => ordered(await catalog.cached(CatalogCategory.all)),
      load: (page, force) async => ordered(
        await catalog.fetch(CatalogCategory.all, page: page, force: force),
      ),
    );
  }

  void _installFeed(
    DramaFeed feed, {
    required String searchQuery,
    required bool resetPage,
  }) {
    _generation++;
    _openingId = null;
    _cancelPreload();
    _dropHandle();
    _feed?.removeListener(_feedChanged);
    _feed?.dispose();
    _feed = feed;
    _searchQuery = searchQuery;
    _index = 0;
    _loading = false;
    _loadError = null;
    _detailDrama = null;
    feed.addListener(_feedChanged);
    if (resetPage && _pages.hasClients) _pages.jumpToPage(0);
    unawaited(feed.reload());
  }

  Future<void> _openVideoSearch() async {
    final query = await showVideoSearchSheet(
      context,
      initialQuery: _searchQuery,
    );
    if (!mounted || query == null) return;
    _searchVideos(query);
  }

  void _searchVideos(String query) {
    final q = query.trim();
    final repository = _repository;
    if (repository == null) return;
    if (q.isEmpty) {
      _installFeed(
        _recommendationFeed(repository),
        searchQuery: '',
        resetPage: true,
      );
      return;
    }
    final catalog = SourceCatalog(repository, SourceSite.byId(_sourceId));
    final feed = DramaFeed(
      load: (page, _) async {
        final result = await catalog.search(q, page: page);
        final items = rankSearchResults(
          result.items,
          q,
          (drama) => [drama.title],
        );
        return CatalogPage(
          items,
          hasMore: result.hasMore,
          warning: result.warning,
          page: result.page,
          fresh: result.fresh,
        );
      },
    );
    _installFeed(feed, searchQuery: q, resetPage: true);
  }

  void _feedChanged() {
    if (!mounted) return;
    final feed = _feed;
    if (feed == null) return;
    final items = feed.items;
    if (items.isNotEmpty && _index >= items.length) {
      _index = items.length - 1;
    }
    setState(() {});
    unawaited(_ensurePlayback());
    _maybeLoadMore();
  }

  void _maybeLoadMore() {
    final feed = _feed;
    if (feed == null || !feed.canLoadMore) return;
    final count = feed.items.length;
    if (count > 0 && _index >= count - 3) unawaited(feed.loadMore());
  }

  void _onPageChanged(int index) {
    final feed = _feed;
    if (feed == null || index < 0 || index >= feed.items.length) return;
    setState(() => _index = index);
    unawaited(_ensurePlayback());
    _maybeLoadMore();
  }

  void _dropHandle() {
    _playingSub?.cancel();
    _playingSub = null;
    _positionSub?.cancel();
    _positionSub = null;
    _videoStarted = false;
    final handle = _handle;
    _handle = null;
    _openedId = '';
    if (handle == null) return;
    handle.session.removeListener(_onSessionChanged);
    handle.dispose();
  }

  void _cancelPreload() {
    _preloadGeneration++;
    _preloadTimer?.cancel();
    _preloadTimer = null;
    _preloadTargetId = '';
    _dropPreloaded();
  }

  void _cancelPendingPreload() {
    _preloadGeneration++;
    _preloadTimer?.cancel();
    _preloadTimer = null;
    if (_preloaded == null) _preloadTargetId = '';
  }

  void _dropPreloaded() {
    final handle = _preloaded;
    _preloaded = null;
    _preloadedId = '';
    handle?.dispose();
  }

  PlaybackHandle? _takePreloaded(String dramaId) {
    if (_preloadedId != dramaId || _preloaded == null) return null;
    final handle = _preloaded;
    _preloaded = null;
    _preloadedId = '';
    return handle;
  }

  void _attachHandle(PlaybackHandle handle, Drama drama) {
    _handle = handle;
    _openedId = drama.id;
    _openingId = null;
    _loading = false;
    _loadError = null;
    _detailDrama = _details[drama.id]?.drama ?? drama;
    handle.session.addListener(_onSessionChanged);
    handle.session.setForeground(
      _active && playerVisible(WidgetsBinding.instance.lifecycleState),
    );
    _watchVideoStart(handle);
  }

  void _watchVideoStart(PlaybackHandle handle) {
    _playingSub?.cancel();
    _positionSub?.cancel();
    _videoStarted = false;
    final player = handle.session.player;
    bool started() {
      if (!mounted || _handle != handle) return true;
      final state = player.state;
      if (!state.playing || state.position <= Duration.zero) return false;
      _playingSub?.cancel();
      _playingSub = null;
      _positionSub?.cancel();
      _positionSub = null;
      if (!_videoStarted) setState(() => _videoStarted = true);
      return true;
    }

    if (started()) return;
    _playingSub = player.stream.playing.listen((_) => started());
    _positionSub = player.stream.position.listen((_) => started());
  }

  void _maybePreloadNext() {
    if (!mounted || !_active) return;
    final feed = _feed;
    final current = _handle;
    if (feed == null || current == null) return;
    if (!current.session.ready || current.session.paused) return;
    final nextIndex = _index + 1;
    if (nextIndex >= feed.items.length) return;
    final next = feed.items[nextIndex];
    if (next.id == _openedId || _preloadTargetId == next.id) return;
    _preloadTimer?.cancel();
    _preloadTimer = null;
    _preloadGeneration++;
    _preloadTargetId = next.id;
    if (_preloadedId != next.id) _dropPreloaded();
    final generation = _preloadGeneration;
    _preloadTimer = Timer(const Duration(milliseconds: 700), () {
      _preloadTimer = null;
      unawaited(_preloadNext(generation, next));
    });
  }

  Future<void> _preloadNext(int generation, Drama drama) async {
    if (!mounted || !_active || generation != _preloadGeneration) return;
    if (_preloadTargetId != drama.id) return;
    final feed = _feed;
    final current = _handle;
    if (feed == null ||
        current == null ||
        !current.session.ready ||
        current.session.paused ||
        current.session.error != null ||
        _index + 1 >= feed.items.length ||
        feed.items[_index + 1].id != drama.id) {
      if (_preloadTargetId == drama.id) _preloadTargetId = '';
      return;
    }
    final repository = _repository;
    if (repository == null) return;
    try {
      unawaited(
        repository.cover(drama).then<void>((_) {}, onError: (Object _) {}),
      );
      final detail = _details[drama.id] ??= await repository.detail(drama);
      if (!mounted || !_active || generation != _preloadGeneration) return;
      final activeHandle = _handle;
      if (activeHandle == null ||
          !activeHandle.session.ready ||
          activeHandle.session.paused ||
          activeHandle.session.error != null) {
        _preloadTargetId = '';
        return;
      }
      if (detail.episodes.isEmpty) return;
      final watch = widget.store.watched(detail.drama.id);
      final episodeIndex = resumeEpisodeIndex(detail.episodes, watch);
      final episode = detail.episodes[episodeIndex];
      final position =
          watch != null && watch.episode == episode.number && !watch.finished
          ? watch.position
          : 0.0;
      final handle = PlaybackHandle(
        repository: repository,
        store: widget.store,
        detail: detail,
        index: episodeIndex,
        position: position,
        autoplay: false,
        preopen: false,
      );
      handle.session.setForeground(false);
      if (!mounted ||
          !_active ||
          generation != _preloadGeneration ||
          _preloadTargetId != drama.id) {
        handle.dispose();
        return;
      }
      if (handle.session.error != null) {
        handle.dispose();
        return;
      }
      _preloaded = handle;
      _preloadedId = drama.id;
    } catch (_) {}
  }

  Future<void> _ensurePlayback() async {
    if (!mounted || !_active) return;
    final repository = _repository;
    final feed = _feed;
    if (repository == null || feed == null || feed.items.isEmpty) return;
    final index = _index.clamp(0, feed.items.length - 1);
    final drama = feed.items[index];
    if (_openedId == drama.id && _handle != null) return;
    if (_openingId == drama.id) return;
    _openingId = drama.id;
    final generation = ++_generation;
    _cancelPendingPreload();
    _dropHandle();
    final preloaded = _takePreloaded(drama.id);
    if (preloaded != null && preloaded.session.error == null) {
      _attachHandle(preloaded, drama);
      preloaded.session.activate();
      preloaded.session.setPlaying(
        _active && playerVisible(WidgetsBinding.instance.lifecycleState),
      );
      setState(() {});
      _maybePreloadNext();
      return;
    }
    preloaded?.dispose();
    setState(() {
      _loading = true;
      _loadError = null;
      _detailDrama = null;
    });
    try {
      final detail = _details[drama.id] ??= await repository.detail(drama);
      if (!mounted || generation != _generation || !_active) return;
      if (detail.episodes.isEmpty) {
        throw StateError(tr('没有可播放的集数'));
      }
      final watch = widget.store.watched(detail.drama.id);
      final episodeIndex = resumeEpisodeIndex(detail.episodes, watch);
      final episode = detail.episodes[episodeIndex];
      final position =
          watch != null && watch.episode == episode.number && !watch.finished
          ? watch.position
          : 0.0;
      AppScope.of(context).backgroundPlayback?.stop();
      final handle = PlaybackHandle(
        repository: repository,
        store: widget.store,
        detail: detail,
        index: episodeIndex,
        position: position,
        autoplay:
            _active && playerVisible(WidgetsBinding.instance.lifecycleState),
        preopen: false,
      );
      if (!mounted || generation != _generation) {
        handle.dispose();
        return;
      }
      _attachHandle(handle, drama);
      setState(() => _loading = false);
      _maybePreloadNext();
    } catch (error) {
      if (!mounted || generation != _generation) return;
      _openingId = null;
      setState(() {
        _loading = false;
        _loadError = error is AppFailure ? error.message : '$error';
      });
    }
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
    _maybePreloadNext();
  }

  void _retryCurrent() {
    _dropHandle();
    _openingId = null;
    _loadError = null;
    _loading = false;
    unawaited(_ensurePlayback());
  }

  void _setControlsVisible(bool visible) {
    if (_controlsVisible == visible) return;
    setState(() => _controlsVisible = visible);
    final immersive = _immersive;
    if (immersive != null) immersive.value = !visible;
    if (_systemUiImmersive == !visible) return;
    _systemUiImmersive = !visible;
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        visible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    );
  }

  void _onSurfaceTap(PlaybackHandle? handle, Offset position, Size size) {
    if (!_controlsVisible) {
      _setControlsVisible(true);
      return;
    }
    if (!inCenterPauseZone(position, size)) return;
    handle?.session.togglePlayback();
  }

  void _openDetail(Drama drama) {
    unawaited(openDramaDetail(context, widget.store, drama));
  }

  Future<void> _toggleFavorite(Drama drama) async {
    try {
      await widget.store.toggleFavorite(drama);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed;
    final items = feed?.items ?? const <Drama>[];
    if (items.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: _emptyState(context)),
      );
    }
    final safe = MediaQuery.paddingOf(context);
    final bottom = safe.bottom + 94;
    final index = _index.clamp(0, items.length - 1);
    final length = items.length;
    final activeDrama = _detailDrama ?? items[index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            scrollDirection: Axis.vertical,
            onPageChanged: _onPageChanged,
            itemCount: length,
            itemBuilder: (context, page) {
              final active = page == index;
              final drama = active ? activeDrama : items[page];
              final handle = active && _openedId == items[page].id
                  ? _handle
                  : null;
              return _slide(
                context,
                drama,
                items[page],
                active,
                handle,
                bottom,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _slide(
    BuildContext context,
    Drama drama,
    Drama original,
    bool active,
    PlaybackHandle? handle,
    double bottom,
  ) {
    final session = handle?.session;
    final loading = handle == null || !_videoStarted;
    final errorText = _loadError ?? session?.error;
    final failed = active && errorText != null && errorText.isNotEmpty;
    final busy = active && !failed && (_loading || loading);
    final paused =
        active &&
        _controlsVisible &&
        !failed &&
        _videoStarted &&
        (session?.paused ?? false);
    final label = _episodeLabel(drama, original, handle);
    return Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _onSurfaceTap(
              handle,
              details.localPosition,
              constraints.biggest,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (handle != null)
                  SwipeControls(
                    session: handle.session,
                    seekEnabled: true,
                    levelsEnabled: false,
                    axisLock: true,
                    seekTop: .20,
                    seekBottom: .70,
                    child: PlayerVideo(
                      handle: handle,
                      player: handle.session.player,
                      orientationFill: true,
                    ),
                  ),
                if (loading)
                  IgnorePointer(
                    child: DramaCover(
                      drama: original,
                      radius: 0,
                      details: false,
                      fit: BoxFit.fitWidth,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (loading && _controlsVisible)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(
                    alpha: handle == null ? .25 : .18,
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x88000000),
                      Color(0x00000000),
                      Color(0xBB000000),
                    ],
                    stops: [0, .42, 1],
                  ),
                ),
              ),
            ),
          ),
        if (busy)
          const Center(
            child: SizedBox.square(
              dimension: 30,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            ),
          ),
        if (paused) const PausedMark(),
        if (failed && _controlsVisible)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    errorText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  TextButton(onPressed: _retryCurrent, child: Text(tr('重试'))),
                ],
              ),
            ),
          ),
        if (active && _controlsVisible)
          Positioned(
            left: 18,
            bottom: bottom,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, MediaQuery.sizeOf(context).width - 106),
              ),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openDetail(drama),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      drama.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                      ),
                    ),
                    if (label.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFE7E7EA),
                          fontSize: 13,
                          height: 1.35,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 6),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (active && _controlsVisible)
          Positioned(
            right: 10,
            bottom: bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (handle != null && handle.session.hasNext) ...[
                  _NextEpisodeAction(
                    onPressed: () => unawaited(handle.session.next()),
                  ),
                  const SizedBox(height: 18),
                ],
                ListenableBuilder(
                  listenable: widget.store,
                  builder: (context, _) {
                    final followed = widget.store.isFavorite(drama.id);
                    return _FavoriteAction(
                      followed: followed,
                      onPressed: () => unawaited(_toggleFavorite(drama)),
                    );
                  },
                ),
                const SizedBox(height: 18),
                _SearchAction(onPressed: () => unawaited(_openVideoSearch())),
                const SizedBox(height: 18),
                _ClearAction(onPressed: () => _setControlsVisible(false)),
              ],
            ),
          ),
      ],
    );
  }

  String _episodeLabel(Drama drama, Drama original, PlaybackHandle? handle) {
    final session = handle?.session;
    final episode = session?.episode;
    if (episode == null || session!.detail.episodes.isEmpty) {
      return [
        SourceSite.byId(drama.source).name,
        drama.category,
      ].where((part) => part.isNotEmpty).join(' · ');
    }
    if (session.detail.episodes.length <= 1) return '';
    return '${episode.label} · ${tr('共 {0} 集', [session.detail.episodes.length])}';
  }

  Widget _emptyState(BuildContext context) {
    final feed = _feed;
    if (!widget.store.canBrowse || widget.store.source.isEmpty) {
      return _message(context, tr('请先选择可用站源'));
    }
    if (feed == null || feed.loading || _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return _message(
      context,
      feed.error.isNotEmpty
          ? feed.error
          : _searchQuery.isNotEmpty
          ? tr('没有找到相关视频')
          : tr('没有可播放的视频'),
      onRetry: () => unawaited(feed.reload(force: true)),
      secondary: _searchQuery.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => unawaited(_openVideoSearch()),
                  child: Text(tr('重新搜索')),
                ),
                TextButton(
                  onPressed: () => _searchVideos(''),
                  child: Text(tr('返回推荐')),
                ),
              ],
            ),
    );
  }

  Widget _message(
    BuildContext context,
    String text, {
    VoidCallback? onRetry,
    Widget? secondary,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.movie_outlined, color: Colors.white70, size: 40),
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(tr('重试'))),
          ?secondary,
        ],
      ),
    ),
  );
}

class _FavoriteAction extends StatelessWidget {
  const _FavoriteAction({required this.followed, required this.onPressed});
  final bool followed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _RoundAction(
        tooltip: followed ? tr('取消收藏') : tr('收藏'),
        onPressed: onPressed,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: Icon(
            followed ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(followed),
            color: followed ? const Color(0xFFFF4F6D) : Colors.white,
            size: 28,
          ),
        ),
      ),
      const SizedBox(height: 2),
      SizedBox(
        width: 56,
        child: Text(
          followed ? tr('已收藏') : tr('收藏'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
          ),
        ),
      ),
    ],
  );
}

class _ClearAction extends StatelessWidget {
  const _ClearAction({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _RoundAction(
        tooltip: tr('清屏'),
        onPressed: onPressed,
        child: const Icon(
          Icons.visibility_off_rounded,
          color: Colors.white,
          size: 28,
        ),
      ),
      const SizedBox(height: 2),
      SizedBox(
        width: 56,
        child: Text(
          tr('清屏'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
          ),
        ),
      ),
    ],
  );
}

class _SearchAction extends StatelessWidget {
  const _SearchAction({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _RoundAction(
        tooltip: tr('搜索'),
        onPressed: onPressed,
        child: const Icon(Icons.search_rounded, color: Colors.white, size: 28),
      ),
      const SizedBox(height: 2),
      SizedBox(
        width: 56,
        child: Text(
          tr('搜索'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
          ),
        ),
      ),
    ],
  );
}

class _NextEpisodeAction extends StatelessWidget {
  const _NextEpisodeAction({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _RoundAction(
        tooltip: tr('下一集'),
        onPressed: onPressed,
        child: const Icon(
          Icons.skip_next_rounded,
          color: Colors.white,
          size: 28,
        ),
      ),
      const SizedBox(height: 2),
      SizedBox(
        width: 56,
        child: Text(
          tr('下一集'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
          ),
        ),
      ),
    ],
  );
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: Colors.black.withValues(alpha: .36),
      foregroundColor: Colors.white,
    ),
    icon: child,
  );
}
