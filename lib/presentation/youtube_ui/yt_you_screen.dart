import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/application.dart';
import 'package:fluxtube/core/operations/math_operations.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/core/player/sleep_timer_controller.dart';
import 'package:fluxtube/core/di/injectable.dart';
import 'package:fluxtube/core/youtube_theme.dart';
import 'package:fluxtube/domain/playlist/models/local_playlist.dart';
import 'package:fluxtube/domain/saved/models/local_store.dart';
import 'package:fluxtube/domain/watch/models/basic_info.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/infrastructure/playlist/local_playlist_service.dart';
import 'package:fluxtube/presentation/saved/widgets/downloads_section.dart';
import 'package:fluxtube/presentation/search/screen_search.dart';
import 'package:fluxtube/presentation/settings/screen_settings.dart';
import 'package:fluxtube/presentation/watch/widgets/player/sleep_timer_sheet.dart';
import 'package:fluxtube/presentation/watch/widgets/queue_sheet.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_category_chip_bar.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_icons.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_settings_screen.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_video_card.dart';
import 'package:fluxtube/widgets/thumbnail_image.dart';
import 'package:fluxtube/widgets/video_options_sheet.dart';
import 'package:go_router/go_router.dart';

enum _YtLibraryFilter { recents, downloaded, playlists, saved, queue }

/// 100% Official YouTube Android "You" / Library screen (exact clone of
/// Screenshots 2 & 3):
///  * Top `Accounts v` pill opening a floating dark account switcher dropdown
///    (profiles list, `+ Add account`, `Manage accounts`)
///  * Top-right Queue bell badge, Search icon, Settings gear
///  * Profile header + two side-by-side pill actions + Watch Stats card
///  * `History >` horizontal carousel with red progress bars & duration pills
///  * `Library` filter chips (`Recents v`, `Downloaded`, `Playlists`, `Saved`,
///    `Queue`) + stacked-thumbnail Library rows for Downloads, Watch later,
///    Queue, and every Local Playlist.
class YtYouScreen extends StatefulWidget {
  const YtYouScreen({super.key});

  @override
  State<YtYouScreen> createState() => _YtYouScreenState();
}

class _YtYouScreenState extends State<YtYouScreen> {
  final LocalPlaylistService _playlistService = LocalPlaylistService();
  bool _accountsMenuOpen = false;
  bool _statsDismissed = false;
  _YtLibraryFilter _libraryFilter = _YtLibraryFilter.recents;
  bool _sortNewestFirst = true;

  @override
  void initState() {
    super.initState();
    _playlistService.addListener(_onPlaylistsChanged);
    _playlistService.load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final profile = context.read<SettingsBloc>().state.currentProfile;
      context
          .read<DownloadBloc>()
          .add(DownloadEvent.getAllDownloads(profileName: profile));
    });
  }

  @override
  void dispose() {
    _playlistService.removeListener(_onPlaylistsChanged);
    super.dispose();
  }

  void _onPlaylistsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bg = YtColors.bg(context);
    final locals = S.of(context);

    return BlocBuilder<SettingsBloc, SettingsState>(
      buildWhen: (p, c) =>
          p.currentProfile != c.currentProfile ||
          p.profiles != c.profiles ||
          p.isHistoryVisible != c.isHistoryVisible,
      builder: (context, settingsState) {
        return BlocBuilder<SavedBloc, SavedState>(
          builder: (context, savedState) {
            return BlocBuilder<DownloadBloc, DownloadState>(
              builder: (context, downloadState) {
                return BlocBuilder<SubscribeBloc, SubscribeState>(
                  builder: (context, subscribeState) {
                    return ListenableBuilder(
                      listenable: Listenable.merge(
                        [PlaybackQueue(), SleepTimerController()],
                      ),
                      builder: (context, _) {
                        final historyVideos = _orderedVideos(
                          savedState.localSavedHistoryVideos,
                        );
                        final savedVideos = _orderedVideos(
                          savedState.localSavedVideos,
                        );
                        final playlists = _playlistService.playlists;
                        final downloadsCount =
                            downloadState.completedDownloads.length;
                        final activeDownloads =
                            downloadState.activeDownloads.length;
                        final subCount =
                            subscribeState.subscribedChannels.length;

                        return Scaffold(
                          backgroundColor: bg,
                          body: Stack(
                            children: [
                              RefreshIndicator(
                                onRefresh: () async {
                                  final profile = settingsState.currentProfile;
                                  context.read<SavedBloc>().add(
                                        SavedEvent.getAllVideoInfoList(
                                          profileName: profile,
                                        ),
                                      );
                                  context.read<DownloadBloc>().add(
                                        DownloadEvent.getAllDownloads(
                                          profileName: profile,
                                        ),
                                      );
                                  await _playlistService.load();
                                },
                                child: CustomScrollView(
                                  slivers: [
                                    SliverToBoxAdapter(
                                      child: SizedBox(
                                        height:
                                            MediaQuery.paddingOf(context).top,
                                      ),
                                    ),
                                    SliverToBoxAdapter(
                                      child: _buildTopBar(
                                        context,
                                        locals,
                                      ),
                                    ),
                                    SliverToBoxAdapter(
                                      child: _buildProfileHeader(
                                        context,
                                        profileName:
                                            settingsState.currentProfile,
                                        subCount: subCount,
                                        locals: locals,
                                      ),
                                    ),
                                    if (!_statsDismissed)
                                      SliverToBoxAdapter(
                                        child: _buildWatchStatsBanner(
                                          context,
                                          history:
                                              savedState.localSavedHistoryVideos,
                                          savedCount:
                                              savedState.localSavedVideos.length,
                                          locals: locals,
                                        ),
                                      ),
                                    if (settingsState.isHistoryVisible)
                                      SliverToBoxAdapter(
                                        child: _buildHistorySection(
                                          context,
                                          historyVideos: historyVideos,
                                          locals: locals,
                                        ),
                                      ),
                                    SliverToBoxAdapter(
                                      child: _buildLibraryHeaderAndChips(
                                        context,
                                        locals,
                                      ),
                                    ),
                                    SliverPadding(
                                      padding: const EdgeInsets.only(bottom: 24),
                                      sliver: SliverList(
                                        delegate: SliverChildListDelegate(
                                          _buildLibraryRows(
                                            context,
                                            locals: locals,
                                            savedVideos: savedVideos,
                                            downloadsCount: downloadsCount,
                                            activeDownloads: activeDownloads,
                                            downloads:
                                                downloadState.completedDownloads,
                                            playlists: playlists,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Floating dark Accounts switcher dropdown (exact Screenshot 2)
                              if (_accountsMenuOpen) ...[
                                Positioned.fill(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onTap: () => setState(
                                        () => _accountsMenuOpen = false),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                                Positioned(
                                  top: MediaQuery.paddingOf(context).top + 52,
                                  left: 14,
                                  child: _buildAccountsDropdown(
                                    context,
                                    settingsState: settingsState,
                                    locals: locals,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  List<LocalStoreVideoInfo> _orderedVideos(List<LocalStoreVideoInfo> list) {
    final copy = List<LocalStoreVideoInfo>.from(list);
    copy.sort((a, b) {
      final at = a.time ?? DateTime(0);
      final bt = b.time ?? DateTime(0);
      return _sortNewestFirst ? bt.compareTo(at) : at.compareTo(bt);
    });
    return copy;
  }

  Widget _buildTopBar(BuildContext context, S locals) {
    final fg = YtColors.textPrimary(context);
    final isDark = YtColors.isDark(context);
    final pillBg =
        isDark ? YtColors.darkAccountPill : YtColors.lightAccountPill;
    final queue = PlaybackQueue();
    final queueCount = queue.isUserManaged ? queue.queue.length : 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Row(
        children: [
          Material(
            color: pillBg,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () =>
                  setState(() => _accountsMenuOpen = !_accountsMenuOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      locals.accounts,
                      style: TextStyle(
                        color: fg,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      _accountsMenuOpen
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 19,
                      color: fg,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          // Queue / Notifications bell icon with YouTube red badge
          IconButton(
            tooltip: locals.queue,
            onPressed: () => QueueSheet.show(context),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.notifications_none_rounded, color: fg, size: 25),
                if (queueCount > 0)
                  Positioned(
                    top: -3,
                    right: -5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 15,
                      ),
                      decoration: BoxDecoration(
                        color: YtColors.red,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        queueCount > 9 ? '9+' : '$queueCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: locals.search,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BlocProvider(
                  create: (_) => getIt<SearchBloc>(),
                  child: const ScreenSearch(),
                ),
              ),
            ),
            icon: Icon(Icons.search, color: fg, size: 25),
          ),
          IconButton(
            tooltip: locals.settings,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ScreenSettings()),
            ),
            icon: Icon(Icons.settings_outlined, color: fg, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountsDropdown(
    BuildContext context, {
    required SettingsState settingsState,
    required S locals,
  }) {
    final menuBg = YtColors.menuBg(context);
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    final divider = YtColors.divider(context);

    return Material(
      color: menuBg,
      elevation: 10,
      shadowColor: Colors.black54,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 248,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Text(
                locals.switchAccounts,
                style: TextStyle(
                  color: muted,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            for (final profile in settingsState.profiles)
              InkWell(
                onTap: () {
                  setState(() => _accountsMenuOpen = false);
                  _switchProfile(context, profile);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      YtProfileAvatar(profileName: profile, size: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          profile == 'default' ? 'Default' : profile,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg,
                            fontSize: 15,
                            fontWeight: settingsState.currentProfile == profile
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (settingsState.currentProfile == profile)
                        Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: YtColors.blue(context),
                        ),
                    ],
                  ),
                ),
              ),
            Divider(height: 1, color: divider),
            InkWell(
              onTap: () {
                setState(() => _accountsMenuOpen = false);
                _showAddProfileDialog(context, locals);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Icon(Icons.add_rounded, color: fg, size: 22),
                    const SizedBox(width: 14),
                    Text(
                      locals.addAccount,
                      style: TextStyle(color: fg, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: () {
                setState(() => _accountsMenuOpen = false);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const YtProfilesSettingsPage(),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, color: fg, size: 21),
                    const SizedBox(width: 14),
                    Text(
                      locals.manageAccounts,
                      style: TextStyle(color: fg, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(
    BuildContext context, {
    required String profileName,
    required int subCount,
    required S locals,
  }) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    final isDark = YtColors.isDark(context);
    final displayName = profileName == 'default' ? 'FluxTube' : profileName;
    final handle = '@${displayName.toLowerCase().replaceAll(' ', '')}';
    final sleep = SleepTimerController();
    final queue = PlaybackQueue();
    final queueCount = queue.isUserManaged ? queue.queue.length : 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              YtProfileAvatar(profileName: displayName, size: 68),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$handle • $subCount ${locals.subscriptions.toLowerCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Two full-width pill buttons matching Screenshot 3 ("View channel" / "Get Premium")
          Row(
            children: [
              Expanded(
                child: Material(
                  color: isDark ? YtColors.darkTintedPill : YtColors.lightTextPrimary,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => QueueSheet.show(context),
                    child: SizedBox(
                      height: 38,
                      child: Center(
                        child: Text(
                          queueCount > 0
                              ? '${locals.queue} ($queueCount)'
                              : locals.queue,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? const Color(0xFF141628) : Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: YtColors.chipBg(context),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      final gp = GlobalPlayerController();
                      SleepTimerSheet.show(
                        context,
                        currentVideoId: gp.currentVideoId,
                        currentPosition: gp.currentPosition,
                        totalDuration: gp.totalDuration,
                      );
                    },
                    child: SizedBox(
                      height: 38,
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (sleep.isActive) ...[
                              const Icon(
                                CupertinoIcons.moon_fill,
                                size: 14,
                                color: YtColors.red,
                              ),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                sleep.isActive
                                    ? sleep.compactBadgeLabel
                                    : locals.autoSleepMode,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fg,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWatchStatsBanner(
    BuildContext context, {
    required List<LocalStoreVideoInfo> history,
    required int savedCount,
    required S locals,
  }) {
    if (history.isEmpty && savedCount == 0) return const SizedBox.shrink();
    final totalSeconds = history.fold<int>(
      0,
      (sum, v) => sum + (v.playbackPosition ?? 0),
    );
    final hours = totalSeconds ~/ 3600;
    final mins = (totalSeconds % 3600) ~/ 60;
    final timeStr = hours > 0 ? '${hours}h ${mins}m' : '${mins}m';
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: YtColors.cardBg(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF0033), Color(0xFF7B2FF7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.bar_chart_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    locals.watchStatsTitle,
                    style: TextStyle(
                      color: fg,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$timeStr ${locals.watchStatsWatched} • ${history.length} ${locals.watchStatsVideos} • $savedCount ${locals.watchStatsSaved}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _statsDismissed = true),
              icon: Icon(Icons.close, size: 19, color: muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistorySection(
    BuildContext context, {
    required List<LocalStoreVideoInfo> historyVideos,
    required S locals,
  }) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => _openFullVideoListPage(
            context,
            title: locals.history,
            isSavedList: false,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Row(
              children: [
                Text(
                  locals.history,
                  style: TextStyle(
                    color: fg,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: fg, size: 22),
              ],
            ),
          ),
        ),
        if (historyVideos.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
            child: Text(
              locals.thereIsNoSavedOrHistoryVideos,
              style: TextStyle(color: muted, fontSize: 13),
            ),
          )
        else
          SizedBox(
            height: 162,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: historyVideos.length.clamp(0, 20),
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) => _YtHistoryCard(
                video: historyVideos[index],
                onTap: () => _openVideo(context, historyVideos[index]),
              ),
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildLibraryHeaderAndChips(BuildContext context, S locals) {
    final fg = YtColors.textPrimary(context);
    const filters = [
      _YtLibraryFilter.recents,
      _YtLibraryFilter.downloaded,
      _YtLibraryFilter.playlists,
      _YtLibraryFilter.saved,
      _YtLibraryFilter.queue,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 8, 8),
          child: Row(
            children: [
              Text(
                locals.library,
                style: TextStyle(
                  color: fg,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: locals.newPlaylist,
                onPressed: () => _showNewPlaylistDialog(context, locals),
                icon: Icon(Icons.add_rounded, color: fg, size: 22),
              ),
            ],
          ),
        ),
        YtChipBar(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          items: [
            YtChipItem(
              label: locals.recents,
              hasDropdown: true,
            ),
            YtChipItem(label: locals.downloaded),
            YtChipItem(label: locals.localPlaylists),
            YtChipItem(label: locals.saved),
            YtChipItem(label: locals.queue),
          ],
          selectedIndex: filters.indexOf(_libraryFilter),
          onSelected: (index) {
            final chosen = filters[index];
            if (chosen == _YtLibraryFilter.recents &&
                _libraryFilter == _YtLibraryFilter.recents) {
              setState(() => _sortNewestFirst = !_sortNewestFirst);
            } else {
              setState(() => _libraryFilter = chosen);
            }
          },
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  List<Widget> _buildLibraryRows(
    BuildContext context, {
    required S locals,
    required List<LocalStoreVideoInfo> savedVideos,
    required int downloadsCount,
    required int activeDownloads,
    required List<dynamic> downloads,
    required List<LocalPlaylist> playlists,
  }) {
    final rows = <Widget>[];
    final queue = PlaybackQueue();

    final showAll = _libraryFilter == _YtLibraryFilter.recents;

    // 1. Downloads row (exact Screenshot 2 & 3 Downloads row with download icon overlay)
    if (showAll || _libraryFilter == _YtLibraryFilter.downloaded) {
      final firstDownloadThumb = downloads.isNotEmpty
          ? (downloads.first.thumbnailUrl as String?)
          : null;
      rows.add(
        _YtLibraryCollectionRow(
          title: locals.downloads,
          subtitle: activeDownloads > 0
              ? '${locals.downloadsCount(downloadsCount)} • $activeDownloads active'
              : (downloadsCount > 0
                  ? locals.downloadsCount(downloadsCount)
                  : null),
          thumbnailUrl: firstDownloadThumb,
          centerOverlayIcon: Icons.download_rounded,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => Scaffold(
                backgroundColor: YtColors.bg(context),
                appBar: AppBar(title: Text(locals.downloads)),
                body: const DownloadsSection(),
              ),
            ),
          ),
        ),
      );
    }

    // 2. Watch later / Saved videos row (exact Screenshot 3 Watch later row)
    if (showAll || _libraryFilter == _YtLibraryFilter.saved) {
      final thumb = savedVideos.isNotEmpty ? savedVideos.first.thumbnail : null;
      rows.add(
        _YtLibraryCollectionRow(
          title: locals.watchLater,
          subtitle: savedVideos.isNotEmpty
              ? '${locals.saved} • ${locals.videoCountLabel(savedVideos.length)}'
              : locals.saved,
          thumbnailUrl: thumb,
          cornerOverlayIcon: Icons.watch_later_outlined,
          onTap: () => _openFullVideoListPage(
            context,
            title: locals.watchLater,
            isSavedList: true,
          ),
        ),
      );
    }

    // 3. Playback Queue row
    if ((showAll && queue.isUserManaged && queue.queue.isNotEmpty) ||
        _libraryFilter == _YtLibraryFilter.queue) {
      final thumb = queue.queue.isNotEmpty ? queue.queue.first.thumbnailUrl : null;
      rows.add(
        _YtLibraryCollectionRow(
          title: locals.queue,
          subtitle: queue.queue.isNotEmpty
              ? locals.videoCountLabel(queue.queue.length)
              : locals.queueEmpty,
          thumbnailUrl: thumb,
          cornerOverlayIcon: Icons.queue_music_rounded,
          onTap: () => QueueSheet.show(context),
        ),
      );
    }

    // 4. Local Playlists rows (exact Screenshot 3 playlist list!)
    if (showAll || _libraryFilter == _YtLibraryFilter.playlists) {
      for (final playlist in playlists) {
        rows.add(
          _YtLibraryCollectionRow(
            title: playlist.name,
            subtitle:
                '${locals.localPlaylists} • ${locals.videoCountLabel(playlist.videoIds.length)}',
            thumbnailUrl: null,
            cornerOverlayIcon: Icons.playlist_play_rounded,
            showTrailingMenu: true,
            onTap: () => context.pushNamed(
              'playlistDetail',
              pathParameters: {'playlistId': playlist.id},
            ),
            onMoreTap: () => _showPlaylistOptions(context, playlist, locals),
          ),
        );
      }
    }

    return rows;
  }

  void _switchProfile(BuildContext context, String profile) {
    context
        .read<SettingsBloc>()
        .add(SettingsEvent.switchProfile(profileName: profile));
    context
        .read<SubscribeBloc>()
        .add(SubscribeEvent.getAllSubscribeList(profileName: profile));
    context
        .read<SavedBloc>()
        .add(SavedEvent.getAllVideoInfoList(profileName: profile));
    context
        .read<DownloadBloc>()
        .add(DownloadEvent.getAllDownloads(profileName: profile));
  }

  void _openVideo(BuildContext context, LocalStoreVideoInfo video) {
    final channelId = video.uploaderId ?? '';
    context.read<WatchBloc>().add(
          WatchEvent.setSelectedVideoBasicDetails(
            details: VideoBasicInfo(
              id: video.id,
              title: video.title,
              thumbnailUrl: video.thumbnail,
              channelName: video.uploaderName,
              channelThumbnailUrl: video.uploaderAvatar,
              channelId: channelId,
              uploaderVerified: video.uploaderVerified,
            ),
          ),
        );
    context.goNamed('watch', pathParameters: {
      'videoId': video.id,
      'channelId': channelId,
    });
  }

  void _openFullVideoListPage(
    BuildContext context, {
    required String title,
    required bool isSavedList,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _YtSavedOrHistoryListPage(
          title: title,
          isSavedList: isSavedList,
        ),
      ),
    );
  }

  void _showAddProfileDialog(BuildContext context, S locals) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(locals.addProfile),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: locals.profileName,
            hintText: locals.enterProfileName,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(locals.cancel),
          ),
          TextButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.addProfile(profileName: name));
              }
              Navigator.pop(ctx);
            },
            child: Text(locals.createAction),
          ),
        ],
      ),
    );
  }

  Future<void> _showNewPlaylistDialog(BuildContext context, S locals) async {
    final controller = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(locals.newPlaylist),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: locals.playlistNameHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(locals.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(locals.createAction),
          ),
        ],
      ),
    );
    controller.dispose();
    if (created != null && created.isNotEmpty) {
      _playlistService.create(created);
    }
  }

  void _showPlaylistOptions(
    BuildContext context,
    LocalPlaylist playlist,
    S locals,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: YtColors.menuBg(context),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(locals.renameAction),
              onTap: () async {
                Navigator.pop(ctx);
                final ctrl = TextEditingController(text: playlist.name);
                final next = await showDialog<String>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: Text(locals.renamePlaylistTitle),
                    content: TextField(
                      controller: ctrl,
                      autofocus: true,
                      decoration: InputDecoration(hintText: locals.newNameHint),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dCtx),
                        child: Text(locals.cancel),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(dCtx, ctrl.text.trim()),
                        child: Text(locals.renameAction),
                      ),
                    ],
                  ),
                );
                ctrl.dispose();
                if (next != null && next.isNotEmpty) {
                  _playlistService.rename(playlist.id, next);
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error),
              title: Text(
                locals.deletePlaylistAction,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _playlistService.delete(playlist.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal History card matching Screenshot 2 & 3 pixel-for-pixel.
class _YtHistoryCard extends StatelessWidget {
  const _YtHistoryCard({
    required this.video,
    required this.onTap,
  });

  final LocalStoreVideoInfo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    final isLive = video.isLive ?? false;
    final duration = video.duration ?? 0;
    final pos = video.playbackPosition ?? 0;
    final progress = (!isLive && duration > 0 && pos > 0)
        ? (pos / duration).clamp(0.0, 1.0)
        : 0.0;
    final menuData = VideoMenuData(
      videoId: video.id,
      channelId: video.uploaderId ?? '',
      title: video.title,
      thumbnailUrl: video.thumbnail,
      channelName: video.uploaderName,
      channelThumbnailUrl: video.uploaderAvatar,
      uploaderVerified: video.uploaderVerified,
      duration: video.duration,
      views: video.views,
      uploadedDate: video.uploadedDate,
      isLive: video.isLive,
    );

    return GestureDetector(
      onTap: onTap,
      onLongPress: () => showVideoOptionsSheet(context, video: menuData),
      child: SizedBox(
        width: 152,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 152,
                height: 86,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (video.thumbnail != null && video.thumbnail!.isNotEmpty)
                      ThumbnailImage.small(
                        url: video.thumbnail!,
                        fit: BoxFit.cover,
                      )
                    else
                      ColoredBox(color: YtColors.chipBg(context)),
                    if (duration > 0 || isLive)
                      Positioned(
                        right: 5,
                        bottom: progress > 0 ? 7 : 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: isLive
                                ? YtColors.liveRed
                                : Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isLive
                                ? S.of(context).live.toUpperCase()
                                : formatDuration(duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    if (progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3,
                          color: YtColors.red,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    video.title ?? S.of(context).noVideoTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.22,
                    ),
                  ),
                ),
                VideoOptionsButton(
                  video: menuData,
                  iconColor: fg,
                  iconSize: 17,
                  padding: const EdgeInsets.all(2),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              video.uploaderName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: muted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stacked-thumbnail Library collection row matching Screenshots 2 & 3.
class _YtLibraryCollectionRow extends StatelessWidget {
  const _YtLibraryCollectionRow({
    required this.title,
    this.subtitle,
    this.thumbnailUrl,
    this.centerOverlayIcon,
    this.cornerOverlayIcon,
    this.showTrailingMenu = false,
    required this.onTap,
    this.onMoreTap,
  });

  final String title;
  final String? subtitle;
  final String? thumbnailUrl;
  final IconData? centerOverlayIcon;
  final IconData? cornerOverlayIcon;
  final bool showTrailingMenu;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;

  @override
  Widget build(BuildContext context) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    final isDark = YtColors.isDark(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            // Iconic stacked-playlist cap + 132x74 rounded-8 thumbnail
            SizedBox(
              width: 132,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 112,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.28)
                          : Colors.black.withValues(alpha: 0.22),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 132,
                      height: 74,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
                            ThumbnailImage.small(
                              url: thumbnailUrl!,
                              fit: BoxFit.cover,
                            )
                          else
                            ColoredBox(color: YtColors.chipBg(context)),
                          if (centerOverlayIcon != null)
                            ColoredBox(
                              color: Colors.black.withValues(alpha: 0.48),
                              child: Center(
                                child: Icon(
                                  centerOverlayIcon,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ),
                          if (cornerOverlayIcon != null)
                            Positioned(
                              right: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(
                                  cornerOverlayIcon,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (showTrailingMenu && onMoreTap != null)
              IconButton(
                onPressed: onMoreTap,
                icon: Icon(Icons.more_horiz, color: fg, size: 20),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen History or Watch Later / Saved videos page opened from [YtYouScreen].
class _YtSavedOrHistoryListPage extends StatefulWidget {
  const _YtSavedOrHistoryListPage({
    required this.title,
    required this.isSavedList,
  });

  final String title;
  final bool isSavedList;

  @override
  State<_YtSavedOrHistoryListPage> createState() =>
      _YtSavedOrHistoryListPageState();
}

class _YtSavedOrHistoryListPageState extends State<_YtSavedOrHistoryListPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    return Scaffold(
      backgroundColor: YtColors.bg(context),
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: locals.clearAll,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmClearAll(context, locals),
          ),
        ],
      ),
      body: BlocBuilder<SavedBloc, SavedState>(
        builder: (context, savedState) {
          final raw = widget.isSavedList
              ? savedState.localSavedVideos
              : savedState.localSavedHistoryVideos;
          final items = raw.where((v) {
            if (_query.isEmpty) return true;
            return (v.title ?? '').toLowerCase().contains(_query) ||
                (v.uploaderName ?? '').toLowerCase().contains(_query);
          }).toList()
            ..sort((a, b) =>
                (b.time ?? DateTime(0)).compareTo(a.time ?? DateTime(0)));

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: SizedBox(
                  height: 38,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v.toLowerCase()),
                    decoration: InputDecoration(
                      hintText: locals.search,
                      prefixIcon: const Icon(Icons.search, size: 19),
                      filled: true,
                      fillColor: YtColors.chipBg(context),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          locals.thereIsNoSavedOrHistoryVideos,
                          style: TextStyle(
                            color: YtColors.textSecondary(context),
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final v = items[index];
                          final dur = v.duration ?? 0;
                          final pos = v.playbackPosition ?? 0;
                          final frac =
                              (!(v.isLive ?? false) && dur > 0 && pos > 0)
                                  ? (pos / dur).clamp(0.0, 1.0)
                                  : null;
                          final channelId = v.uploaderId ?? '';
                          return YtVideoCard(
                            title: v.title ?? locals.noVideoTitle,
                            thumbnailUrl: v.thumbnail,
                            channelName: v.uploaderName,
                            channelAvatarUrl: v.uploaderAvatar,
                            channelId: channelId,
                            views: v.views,
                            uploadedDate: v.uploadedDate,
                            durationSeconds: v.duration,
                            isLive: v.isLive ?? false,
                            watchedFraction: frac,
                            menuData: VideoMenuData(
                              videoId: v.id,
                              channelId: channelId,
                              title: v.title,
                              thumbnailUrl: v.thumbnail,
                              channelName: v.uploaderName,
                              channelThumbnailUrl: v.uploaderAvatar,
                              uploaderVerified: v.uploaderVerified,
                              duration: v.duration,
                              views: v.views,
                              uploadedDate: v.uploadedDate,
                              isLive: v.isLive,
                            ),
                            onTap: () {
                              context.read<WatchBloc>().add(
                                    WatchEvent.setSelectedVideoBasicDetails(
                                      details: VideoBasicInfo(
                                        id: v.id,
                                        title: v.title,
                                        thumbnailUrl: v.thumbnail,
                                        channelName: v.uploaderName,
                                        channelThumbnailUrl: v.uploaderAvatar,
                                        channelId: channelId,
                                        uploaderVerified: v.uploaderVerified,
                                      ),
                                    ),
                                  );
                              context.goNamed('watch', pathParameters: {
                                'videoId': v.id,
                                'channelId': channelId,
                              });
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmClearAll(BuildContext context, S locals) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          widget.isSavedList ? locals.clearAllSaved : locals.clearAllHistory,
        ),
        content: Text(
          widget.isSavedList
              ? locals.clearAllSavedConfirm
              : locals.clearAllHistoryConfirm,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(locals.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              final savedBloc = context.read<SavedBloc>();
              final profile = context.read<SettingsBloc>().state.currentProfile;
              final list = widget.isSavedList
                  ? savedBloc.state.localSavedVideos
                  : savedBloc.state.localSavedHistoryVideos;
              for (final video in list) {
                savedBloc.add(
                  SavedEvent.addVideoInfo(
                    videoInfo: LocalStoreVideoInfo(
                      id: video.id,
                      title: video.title,
                      views: video.views,
                      thumbnail: video.thumbnail,
                      uploadedDate: video.uploadedDate,
                      uploaderAvatar: video.uploaderAvatar,
                      uploaderName: video.uploaderName,
                      uploaderId: video.uploaderId,
                      uploaderSubscriberCount: video.uploaderSubscriberCount,
                      duration: video.duration,
                      uploaderVerified: video.uploaderVerified,
                      isSaved: widget.isSavedList ? false : video.isSaved,
                      isHistory: widget.isSavedList ? video.isHistory : false,
                      isLive: video.isLive,
                      playbackPosition: video.playbackPosition,
                    ),
                    profileName: profile,
                  ),
                );
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(locals.clearAll),
          ),
        ],
      ),
    );
  }
}
