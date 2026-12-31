import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/settings/settings_bloc.dart';
import 'package:fluxtube/core/config/ui_design_config.dart';
import 'package:fluxtube/core/constants.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/core/player/sleep_timer_controller.dart';
import 'package:fluxtube/core/youtube_theme.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/presentation/watch/widgets/player/sleep_timer_sheet.dart';
import 'package:fluxtube/presentation/watch/widgets/queue_sheet.dart';

/// Compact interactive bar on the Watch screen that gives one-tap access to:
///  * the drag-and-drop playback queue (with next-up preview & count)
///  * the persistent Autoplay toggle switch (always visible even when the
///    video player overlay controls have auto-hidden).
class WatchQueueBar extends StatelessWidget {
  const WatchQueueBar({
    super.key,
    required this.currentVideoId,
  });

  final String currentVideoId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([PlaybackQueue(), SleepTimerController()]),
      builder: (context, _) {
        final playbackQueue = PlaybackQueue();
        final sleepTimer = SleepTimerController();
        final queue = playbackQueue.queue;
        final nextVideo = playbackQueue.nextAfter(currentVideoId);
        final isUserQueue = playbackQueue.isUserManaged;
        final count = queue.length;
        final isSleepActive = sleepTimer.isActive;
        final isYt = UiDesignScope.isYouTube(context);

        return BlocSelector<SettingsBloc, SettingsState, bool>(
          selector: (state) => state.isAutoplayEnabled,
          builder: (context, isAutoplayEnabled) {
            return Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              decoration: BoxDecoration(
                color: isYt
                    ? YtColors.cardBg(context)
                    : scheme.surfaceContainerHigh,
                borderRadius:
                    isYt ? BorderRadius.circular(12) : AppRadius.borderLg,
                border: Border.all(
                  color: isYt
                      ? YtColors.divider(context)
                      : ((isUserQueue || isSleepActive)
                          ? scheme.primary.withValues(alpha: 0.35)
                          : scheme.outlineVariant.withValues(alpha: 0.28)),
                ),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: AppRadius.borderLg,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => QueueSheet.show(context),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isUserQueue
                                    ? scheme.primary.withValues(alpha: 0.16)
                                    : scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.queue_music_rounded,
                                size: 18,
                                color: isUserQueue
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        locals.queue,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (count > 0) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isUserQueue
                                                ? scheme.primary
                                                : scheme
                                                    .surfaceContainerHighest,
                                            borderRadius: AppRadius.borderFull,
                                          ),
                                          child: Text(
                                            '$count',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: isUserQueue
                                                  ? scheme.onPrimary
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    nextVideo != null &&
                                            nextVideo.id != currentVideoId
                                        ? '${locals.upNext}: ${nextVideo.title ?? locals.noVideoTitle}'
                                        : (count > 0
                                            ? locals.dragToReorder
                                            : locals.queueEmpty),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Quick Auto Sleep trigger button
                            Tooltip(
                              message: locals.autoSleepMode,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _openSleepSheet(context),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isSleepActive
                                        ? scheme.primary.withValues(alpha: 0.16)
                                        : scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.7),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isSleepActive
                                        ? CupertinoIcons.moon_fill
                                        : CupertinoIcons.moon,
                                    size: 16,
                                    color: isSleepActive
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Inline Autoplay toggle directly on the video player page
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () =>
                                  _toggleAutoplay(context, isAutoplayEnabled),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                                decoration: BoxDecoration(
                                  color: isAutoplayEnabled
                                      ? scheme.primary.withValues(alpha: 0.14)
                                      : scheme.surfaceContainerHighest
                                          .withValues(alpha: 0.7),
                                  borderRadius: AppRadius.borderFull,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isAutoplayEnabled
                                          ? CupertinoIcons.play_circle_fill
                                          : CupertinoIcons.pause_circle,
                                      size: 15,
                                      color: isAutoplayEnabled
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      locals.autoplay,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: isAutoplayEnabled
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    SizedBox(
                                      height: 24,
                                      child: Transform.scale(
                                        scale: 0.72,
                                        child: Switch.adaptive(
                                          value: isAutoplayEnabled,
                                          onChanged: (_) => _toggleAutoplay(
                                              context, isAutoplayEnabled),
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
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
                    ),
                    if (isSleepActive) ...[
                      Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                      InkWell(
                        onTap: () => _openSleepSheet(context),
                        child: Container(
                          color: scheme.primary.withValues(alpha: 0.08),
                          padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.moon_zzz_fill,
                                size: 15,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  '${locals.autoSleepMode}: ${sleepTimerStatusLabel(context, sleepTimer)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ),
                              if (sleepTimer.mode !=
                                  SleepTimerMode.endOfQueue) ...[
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    if (sleepTimer.mode ==
                                            SleepTimerMode.endOfVideo ||
                                        sleepTimer.mode ==
                                            SleepTimerMode.videoCount) {
                                      sleepTimer.extendVideos(1);
                                    } else {
                                      sleepTimer
                                          .extend(const Duration(minutes: 5));
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.primary
                                          .withValues(alpha: 0.16),
                                      borderRadius: AppRadius.borderFull,
                                    ),
                                    child: Text(
                                      (sleepTimer.mode ==
                                                  SleepTimerMode.endOfVideo ||
                                              sleepTimer.mode ==
                                                  SleepTimerMode.videoCount)
                                          ? '+1v'
                                          : '+5m',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: scheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  sleepTimer.cancel();
                                },
                                child: Icon(
                                  CupertinoIcons.xmark_circle_fill,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openSleepSheet(BuildContext context) {
    HapticFeedback.selectionClick();
    final globalPlayer = GlobalPlayerController();
    SleepTimerSheet.show(
      context,
      currentVideoId: currentVideoId,
      currentPosition: globalPlayer.currentPosition,
      totalDuration: globalPlayer.totalDuration,
    );
  }

  void _toggleAutoplay(BuildContext context, bool currentValue) {
    HapticFeedback.selectionClick();
    context.read<SettingsBloc>().add(SettingsEvent.toggleAutoplay());
    final locals = S.of(context);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(!currentValue ? locals.autoplayOn : locals.autoplayOff),
          duration: const Duration(milliseconds: 1200),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}
