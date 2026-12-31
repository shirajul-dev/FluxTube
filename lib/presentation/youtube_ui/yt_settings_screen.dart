import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/application.dart';
import 'package:fluxtube/core/app_info.dart';
import 'package:fluxtube/core/config/ui_design_config.dart';
import 'package:fluxtube/core/enums.dart';
import 'package:fluxtube/core/locals.dart';
import 'package:fluxtube/core/model/language_model.dart';
import 'package:fluxtube/core/model/region_model.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/core/player/sleep_timer_controller.dart';
import 'package:fluxtube/core/regions.dart';
import 'package:fluxtube/core/services/update_checker.dart';
import 'package:fluxtube/core/youtube_theme.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/presentation/settings/utils/launch_url.dart';
import 'package:fluxtube/presentation/settings/widgets/backup_section.dart';
import 'package:fluxtube/presentation/settings/widgets/new_video_notification_tile.dart';
import 'package:fluxtube/presentation/settings/widgets/profiles_section.dart';
import 'package:fluxtube/presentation/watch/widgets/player/sleep_timer_sheet.dart';
import 'package:go_router/go_router.dart';

/// 100% Official YouTube Android Settings hub matching Screenshots 1 & 4:
/// flat `#0F0F0F` / `#FFFFFF` canvas, zero card containers, crisp outline
/// icons on the hub, and flat iconless rows with YouTube blue switches on
/// sub-pages like [YtGeneralSettingsPage].
class YtSettingsScreen extends StatelessWidget {
  const YtSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    final bg = YtColors.bg(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(title: Text(locals.settings)),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              _YtHubRow(
                icon: Icons.settings_outlined,
                title: locals.generalSettings,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const YtGeneralSettingsPage(),
                  ),
                ),
              ),
              _YtHubRow(
                icon: Icons.play_circle_outline_rounded,
                title: locals.videoAndPlayback,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const YtVideoPlaybackSettingsPage(),
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: SleepTimerController(),
                builder: (context, _) {
                  final sleep = SleepTimerController();
                  return _YtHubRow(
                    icon: sleep.isActive
                        ? CupertinoIcons.moon_fill
                        : CupertinoIcons.moon,
                    title: locals.autoSleepMode,
                    subtitle: sleep.isActive
                        ? sleepTimerStatusLabel(context, sleep)
                        : null,
                    onTap: () {
                      final gp = GlobalPlayerController();
                      SleepTimerSheet.show(
                        context,
                        currentVideoId: gp.currentVideoId,
                        currentPosition: gp.currentPosition,
                        totalDuration: gp.totalDuration,
                      );
                    },
                  );
                },
              ),
              _YtHubRow(
                icon: Icons.switch_account_outlined,
                title: locals.profiles,
                subtitle: state.currentProfile,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const YtProfilesSettingsPage(),
                  ),
                ),
              ),
              _YtHubRow(
                icon: Icons.skip_next_outlined,
                title: locals.sponsorBlock,
                subtitle: state.isSponsorBlockEnabled ? 'On' : 'Off',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const YtSponsorBlockSettingsPage(),
                  ),
                ),
              ),
              _YtHubRow(
                icon: Icons.subtitles_outlined,
                title: locals.subtitleSize,
                onTap: () => _pickSubtitleSize(context, state, locals),
              ),
              _YtHubRow(
                icon: Icons.notifications_none_rounded,
                title: locals.newVideoNotifications,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: bg,
                      appBar: AppBar(title: Text(locals.newVideoNotifications)),
                      body: const Padding(
                        padding: EdgeInsets.all(16),
                        child: NewVideoNotificationTile(),
                      ),
                    ),
                  ),
                ),
              ),
              _YtHubRow(
                icon: Icons.cloud_upload_outlined,
                title: locals.backupRestore,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: bg,
                      appBar: AppBar(title: Text(locals.backupRestore)),
                      body: const SingleChildScrollView(
                        padding: EdgeInsets.all(16),
                        child: BackupSettingsSection(),
                      ),
                    ),
                  ),
                ),
              ),
              if (state.ytService != YouTubeServices.newpipe.name)
                _YtHubRow(
                  icon: Icons.dns_outlined,
                  title: locals.instances,
                  subtitle: state.instance,
                  onTap: () => context.goNamed('instances'),
                ),
              _YtHubRow(
                icon: Icons.info_outline_rounded,
                title: locals.about,
                subtitle:
                    '${AppInfo.developerInfos.first.name}${state.version != null && state.version!.isNotEmpty ? ' • v${state.version}' : ''}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const YtAboutSettingsPage(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 100% Pixel-Perfect Clone of Screenshots 1 & 4 (`General` Settings screen).
class YtGeneralSettingsPage extends StatelessWidget {
  const YtGeneralSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    return Scaffold(
      backgroundColor: YtColors.bg(context),
      appBar: AppBar(title: Text(locals.generalSettings)),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          final language = languages.firstWhere(
            (l) => l.code == state.defaultLanguage,
            orElse: () =>
                LanguageModel(name: locals.unknown, code: locals.unknown),
          );
          final region = regions.firstWhere(
            (r) => r.code == state.defaultRegion,
            orElse: () =>
                RegionModel(name: locals.unknown, code: locals.unknown),
          );

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              // Live UI Design Style switcher (YouTube Official <-> FluxTube Original)
              if (UiDesignConfig.allowRuntimeSwitch)
                ListenableBuilder(
                  listenable: UiDesignController(),
                  builder: (context, _) {
                    final ctrl = UiDesignController();
                    return _YtFlatRow(
                      title: locals.uiDesignStyle,
                      subtitle: ctrl.isYouTube
                          ? locals.uiDesignYouTube
                          : locals.uiDesignOriginal,
                      onTap: () => _pickUiDesignStyle(context, ctrl, locals),
                    );
                  },
                ),
              _YtFlatRow(
                title: locals.appearance,
                subtitle: locals.appearanceDescription,
                onTap: () => _pickThemeMode(context, state.themeMode, locals),
              ),
              _YtFlatRow(
                title: locals.language,
                subtitle: language.name,
                onTap: () => context.goNamed('languages'),
              ),
              _YtFlatRow(
                title: locals.region,
                subtitle: region.name,
                onTap: () => context.goNamed('regions'),
              ),
              _YtFlatRow(
                title: locals.homeFeedMode,
                subtitle: _homeFeedLabel(state.homeFeedMode, locals),
                onTap: () =>
                    _pickHomeFeedMode(context, state.homeFeedMode, locals),
              ),
              _YtFlatSwitchRow(
                title: locals.autoplay,
                subtitle: locals.autoplayDescription,
                value: state.isAutoplayEnabled,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleAutoplay()),
              ),
              _YtFlatSwitchRow(
                title: locals.openInBrowser,
                subtitle: locals.openLinksExternally,
                value: state.openLinksInBrowser,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleOpenLinksInBrowser()),
              ),
              _YtFlatSwitchRow(
                title: locals.retrieveDislikes,
                subtitle: locals.retrieveDislikeCounts,
                value: state.isDislikeVisible,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleDislikeVisibility()),
              ),
              _YtFlatSwitchRow(
                title: locals.hideComments,
                subtitle: locals.hideCommentsButtonFromWatchScreen,
                value: state.isHideComments,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleCommentVisibility()),
              ),
              _YtFlatSwitchRow(
                title: locals.hideRelated,
                subtitle: locals.hideRelatedVideosFromWatchScreen,
                value: state.isHideRelated,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleRelatedVideoVisibility()),
              ),
              _YtFlatSwitchRow(
                title: locals.history,
                subtitle: locals.disableVideoHistory,
                value: !state.isHistoryVisible,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleHistoryVisibility()),
              ),
              _YtFlatSwitchRow(
                title: locals.searchHistoryEnabled,
                subtitle: locals.searchHistoryEnabledDescription,
                value: state.isSearchHistoryEnabled,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleSearchHistoryEnabled()),
              ),
              if (state.isSearchHistoryEnabled)
                _YtFlatSwitchRow(
                  title: locals.showSearchHistory,
                  subtitle: locals.showSearchHistoryDescription,
                  value: state.isSearchHistoryVisible,
                  onChanged: (_) => context
                      .read<SettingsBloc>()
                      .add(SettingsEvent.toggleSearchHistoryVisibility()),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Flat YouTube-style Video & Playback settings sub-page.
class YtVideoPlaybackSettingsPage extends StatelessWidget {
  const YtVideoPlaybackSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    return Scaffold(
      backgroundColor: YtColors.bg(context),
      appBar: AppBar(title: Text(locals.videoAndPlayback)),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              _YtFlatRow(
                title: locals.defaultQuality,
                subtitle: state.defaultQuality,
                onTap: () => _pickQuality(context, state.defaultQuality, locals),
              ),
              _YtFlatRow(
                title: locals.youtubeService,
                subtitle: state.ytService == YouTubeServices.newpipe.name
                    ? locals.serviceNewPipe
                    : locals.serviceInvidious,
                onTap: () => _pickService(context, state.ytService, locals),
              ),
              _YtFlatRow(
                title: locals.videoFit,
                subtitle: state.videoFitMode,
                onTap: () => _pickFitMode(context, state.videoFitMode, locals),
              ),
              _YtFlatRow(
                title: locals.skipInterval,
                subtitle: '${state.skipInterval} ${locals.seconds}',
                onTap: () =>
                    _pickSkipInterval(context, state.skipInterval, locals),
              ),
              ListenableBuilder(
                listenable: SleepTimerController(),
                builder: (context, _) {
                  final sleep = SleepTimerController();
                  return _YtFlatRow(
                    title: locals.autoSleepMode,
                    subtitle: sleep.isActive
                        ? sleepTimerStatusLabel(context, sleep)
                        : locals.autoSleepDescription,
                    onTap: () {
                      final gp = GlobalPlayerController();
                      SleepTimerSheet.show(
                        context,
                        currentVideoId: gp.currentVideoId,
                        currentPosition: gp.currentPosition,
                        totalDuration: gp.totalDuration,
                      );
                    },
                  );
                },
              ),
              _YtFlatSwitchRow(
                title: locals.autoplay,
                subtitle: locals.autoplayDescription,
                value: state.isAutoplayEnabled,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleAutoplay()),
              ),
              _YtFlatSwitchRow(
                title: locals.pauseOnCall,
                subtitle: locals.audioFocusDescription,
                value: state.isAudioFocusEnabled,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleAudioFocus()),
              ),
              _YtFlatSwitchRow(
                title: locals.hlsPlayer,
                subtitle: locals.enableHlsPlayerDescription,
                value: state.isHlsPlayer,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleHlsPlayer()),
              ),
              _YtFlatSwitchRow(
                title: locals.disablePipPlayer,
                value: state.isPipDisabled,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.togglePipPlayer()),
              ),
              if (Platform.isAndroid && !state.isPipDisabled)
                _YtFlatSwitchRow(
                  title: locals.autoPip,
                  subtitle: locals.autoPipDescription,
                  value: state.isAutoPipEnabled,
                  onChanged: (_) => context
                      .read<SettingsBloc>()
                      .add(SettingsEvent.toggleAutoPip()),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Flat YouTube-style SponsorBlock sub-page.
class YtSponsorBlockSettingsPage extends StatelessWidget {
  const YtSponsorBlockSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    return Scaffold(
      backgroundColor: YtColors.bg(context),
      appBar: AppBar(title: Text(locals.sponsorBlock)),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          final cats = <(String, String)>[
            ('sponsor', locals.sponsor),
            ('intro', locals.intro),
            ('outro', locals.outro),
            ('selfpromo', locals.selfPromotion),
            ('interaction', locals.interaction),
            ('music_offtopic', locals.musicOfftopic),
          ];
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              _YtFlatSwitchRow(
                title: locals.sponsorBlock,
                subtitle: locals.sponsorBlockDescription,
                value: state.isSponsorBlockEnabled,
                onChanged: (_) => context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.toggleSponsorBlock()),
              ),
              if (state.isSponsorBlockEnabled)
                for (final entry in cats)
                  _YtFlatSwitchRow(
                    title: entry.$2,
                    value: state.sponsorBlockCategories.contains(entry.$1),
                    onChanged: (_) {
                      final next =
                          List<String>.from(state.sponsorBlockCategories);
                      if (next.contains(entry.$1)) {
                        next.remove(entry.$1);
                      } else {
                        next.add(entry.$1);
                      }
                      context.read<SettingsBloc>().add(
                            SettingsEvent.setSponsorBlockCategories(
                              categories: next,
                            ),
                          );
                    },
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Manage profiles / accounts page reachable from both YouTube Settings and
/// the `Accounts v` dropdown.
class YtProfilesSettingsPage extends StatelessWidget {
  const YtProfilesSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    return Scaffold(
      backgroundColor: YtColors.bg(context),
      appBar: AppBar(title: Text(locals.manageAccounts)),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: ProfilesSettingsSection(),
      ),
    );
  }
}

/// Flat YouTube-style About sub-page featuring Developer Md Shirajul Islam.
class YtAboutSettingsPage extends StatefulWidget {
  const YtAboutSettingsPage({super.key});

  @override
  State<YtAboutSettingsPage> createState() => _YtAboutSettingsPageState();
}

class _YtAboutSettingsPageState extends State<YtAboutSettingsPage> {
  bool _checking = false;

  Future<void> _checkUpdates() async {
    if (_checking) return;
    setState(() => _checking = true);
    await UpdateChecker().checkManually(context);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    return Scaffold(
      backgroundColor: YtColors.bg(context),
      appBar: AppBar(title: Text(locals.about)),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              _YtFlatRow(
                title: locals.developer,
                subtitle:
                    '${AppInfo.developerInfos.first.name} (${AppInfo.developerInfos.first.url})',
                onTap: () => urlLaunch(
                  AppInfo.developerInfos.first.url,
                  openInBrowser: true,
                ),
              ),
              _YtFlatRow(
                title: locals.translators,
                onTap: () => context.goNamed('translators'),
              ),
              _YtFlatRow(
                title: locals.checkForUpdates,
                subtitle: _checking ? locals.testing : null,
                onTap: _checkUpdates,
              ),
              _YtFlatRow(
                title: locals.version,
                subtitle: state.version ?? '',
                onLongPress: () => context.goNamed('debug'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================================
// SHARED FLAT YOUTUBE SETTINGS ROWS (MATCHING SCREENSHOTS 1 & 4)
// ============================================================================

class _YtHubRow extends StatelessWidget {
  const _YtHubRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 23),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: muted, fontSize: 13.5),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _YtFlatRow extends StatelessWidget {
  const _YtFlatRow({
    required this.title,
    this.subtitle,
    this.onTap,
    this.onLongPress,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: fg,
                fontSize: 16,
                fontWeight: FontWeight.w400,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                subtitle!,
                style: TextStyle(
                  color: muted,
                  fontSize: 13.5,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _YtFlatSwitchRow extends StatelessWidget {
  const _YtFlatSwitchRow({
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: muted,
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PICKER DIALOG HELPERS
// ============================================================================

void _pickUiDesignStyle(
  BuildContext context,
  UiDesignController ctrl,
  S locals,
) {
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.uiDesignStyle),
      children: [
        _YtRadioOption(
          label: locals.uiDesignYouTube,
          selected: ctrl.isYouTube,
          onTap: () {
            ctrl.setStyle(UiDesignStyle.youtube);
            Navigator.pop(ctx);
          },
        ),
        _YtRadioOption(
          label: locals.uiDesignOriginal,
          selected: ctrl.isOriginal,
          onTap: () {
            ctrl.setStyle(UiDesignStyle.original);
            Navigator.pop(ctx);
          },
        ),
      ],
    ),
  );
}

void _pickThemeMode(BuildContext context, String current, S locals) {
  final options = <(String, String)>[
    ('system', locals.themeSystem),
    ('light', locals.themeLight),
    ('dark', locals.themeDark),
    ('oled', locals.themeOled),
    ('dynamic', locals.themeDynamic),
  ];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.appearance),
      children: [
        for (final opt in options)
          _YtRadioOption(
            label: opt.$2,
            selected: current == opt.$1,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.changeTheme(themeMode: opt.$1));
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

void _pickHomeFeedMode(BuildContext context, String current, S locals) {
  final options = <(String, String)>[
    (HomeFeedMode.feedOrTrending.name, 'Auto (Feed / Trending)'),
    (HomeFeedMode.feedOnly.name, 'Subscriptions feed only'),
    (HomeFeedMode.trendingOnly.name, 'Trending only'),
  ];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.homeFeedMode),
      children: [
        for (final opt in options)
          _YtRadioOption(
            label: opt.$2,
            selected: current == opt.$1,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.setHomeFeedMode(mode: opt.$1));
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

String _homeFeedLabel(String mode, S locals) {
  if (mode == HomeFeedMode.feedOnly.name) return 'Subscriptions feed only';
  if (mode == HomeFeedMode.trendingOnly.name) return 'Trending only';
  return 'Auto (Feed / Trending)';
}

void _pickQuality(BuildContext context, String current, S locals) {
  const qualities = ['144p', '240p', '360p', '480p', '720p', '1080p', '1440p'];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.defaultQuality),
      children: [
        for (final q in qualities)
          _YtRadioOption(
            label: q,
            selected: current == q,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.getDefaultQuality(quality: q));
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

void _pickService(BuildContext context, String current, S locals) {
  final options = <(YouTubeServices, String)>[
    if (Platform.isAndroid) (YouTubeServices.newpipe, locals.serviceNewPipe),
    (YouTubeServices.invidious, locals.serviceInvidious),
  ];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.youtubeService),
      children: [
        for (final opt in options)
          _YtRadioOption(
            label: opt.$2,
            selected: current == opt.$1.name,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.setYTService(service: opt.$1));
              if (opt.$1 == YouTubeServices.invidious) {
                context
                    .read<SettingsBloc>()
                    .add(SettingsEvent.fetchInvidiousInstances());
              }
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

void _pickFitMode(BuildContext context, String current, S locals) {
  final options = <(String, String)>[
    ('contain', locals.videoFitContain),
    ('cover', locals.videoFitCover),
    ('fill', locals.videoFitFill),
    ('fitWidth', locals.videoFitFitWidth),
    ('fitHeight', locals.videoFitFitHeight),
  ];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.videoFit),
      children: [
        for (final opt in options)
          _YtRadioOption(
            label: opt.$2,
            selected: current == opt.$1,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.setVideoFitMode(fitMode: opt.$1));
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

void _pickSkipInterval(BuildContext context, int current, S locals) {
  const values = [5, 10, 15, 30, 60];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.skipInterval),
      children: [
        for (final s in values)
          _YtRadioOption(
            label: '$s ${locals.seconds}',
            selected: current == s,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.setSkipInterval(seconds: s));
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

void _pickSubtitleSize(BuildContext context, SettingsState state, S locals) {
  final options = <(double, String)>[
    (24.0, locals.subtitleSizeSmall),
    (32.0, locals.subtitleSizeMedium),
    (42.0, locals.subtitleSizeLarge),
    (54.0, locals.subtitleSizeExtraLarge),
  ];
  showDialog<void>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(locals.subtitleSize),
      children: [
        for (final opt in options)
          _YtRadioOption(
            label: opt.$2,
            selected: state.subtitleSize == opt.$1,
            onTap: () {
              context
                  .read<SettingsBloc>()
                  .add(SettingsEvent.setSubtitleSize(size: opt.$1));
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );
}

class _YtRadioOption extends StatelessWidget {
  const _YtRadioOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = YtColors.textPrimary(context);
    final blue = YtColors.blue(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 21,
              color: selected ? blue : YtColors.textSecondary(context),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: fg, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
