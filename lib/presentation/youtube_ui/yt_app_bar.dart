import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/search/search_bloc.dart';
import 'package:fluxtube/core/di/injectable.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/core/player/sleep_timer_controller.dart';
import 'package:fluxtube/core/youtube_theme.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/presentation/search/screen_search.dart';
import 'package:fluxtube/presentation/settings/screen_settings.dart';
import 'package:fluxtube/presentation/watch/widgets/player/sleep_timer_sheet.dart';
import 'package:fluxtube/presentation/watch/widgets/queue_sheet.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_icons.dart';

/// Official YouTube Android solid flat top app bar (`52dp`) used on Home and
/// Subscriptions tabs when [UiDesignStyle.youtube] is active.
class YtAppBar extends StatelessWidget implements PreferredSizeWidget {
  const YtAppBar({super.key});

  static const double barHeight = 52;

  @override
  Size get preferredSize => const Size.fromHeight(barHeight);

  @override
  Widget build(BuildContext context) {
    final bg = YtColors.bg(context);
    final fg = YtColors.textPrimary(context);
    final locals = S.of(context);

    return ColoredBox(
      color: bg,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: SizedBox(
          height: barHeight,
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 4),
            child: Row(
              children: [
                const YtBrandWordmark(),
                const Spacer(),
                // Live Auto Sleep pill when active
                ListenableBuilder(
                  listenable: SleepTimerController(),
                  builder: (context, _) {
                    final sleep = SleepTimerController();
                    if (!sleep.isActive) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          final gp = GlobalPlayerController();
                          SleepTimerSheet.show(
                            context,
                            currentVideoId: gp.currentVideoId,
                            currentPosition: gp.currentPosition,
                            totalDuration: gp.totalDuration,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: YtColors.red,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.moon_fill,
                                size: 13,
                                color: Colors.white,
                              ),
                              if (sleep.compactBadgeLabel.isNotEmpty) ...[
                                const SizedBox(width: 4),
                                Text(
                                  sleep.compactBadgeLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
                // Live Queue badge icon (styled like YouTube's bell badge)
                ListenableBuilder(
                  listenable: PlaybackQueue(),
                  builder: (context, _) {
                    final queue = PlaybackQueue();
                    final showBadge =
                        queue.isUserManaged && queue.queue.isNotEmpty;
                    final count = queue.queue.length;
                    return IconButton(
                      tooltip: locals.queue,
                      onPressed: () => QueueSheet.show(context),
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            Icons.queue_music_rounded,
                            color: fg,
                            size: 23,
                          ),
                          if (showBadge)
                            Positioned(
                              top: -4,
                              right: -6,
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
                                  count > 9 ? '9+' : '$count',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
                // Search icon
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
                  icon: Icon(Icons.search, color: fg, size: 24),
                ),
                // Settings gear
                IconButton(
                  tooltip: locals.settings,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ScreenSettings()),
                  ),
                  icon: Icon(Icons.settings_outlined, color: fg, size: 22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
