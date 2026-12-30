import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluxtube/core/constants.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/core/player/sleep_timer_controller.dart';
import 'package:fluxtube/generated/l10n.dart';

/// Human-readable status summary for the currently active Auto Sleep timer.
String sleepTimerStatusLabel(
  BuildContext context,
  SleepTimerController controller,
) {
  final locals = S.of(context);
  if (!controller.isActive) return locals.sleepTimerOff;
  if (controller.awaitingVideoEnd) return locals.sleepStoppingAfterVideo;

  switch (controller.mode!) {
    case SleepTimerMode.countdown:
      return SleepTimerController.formatCompactDuration(
        controller.remainingDuration,
      );
    case SleepTimerMode.scheduledTime:
      final target = controller.targetDateTime;
      if (target == null) return locals.sleepTimerOff;
      final formatted = MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(target),
      );
      return locals.sleepStopAtTime(formatted);
    case SleepTimerMode.endOfVideo:
      return locals.sleepTimerEndOfVideo;
    case SleepTimerMode.videoCount:
      return locals.sleepVideosLeft(controller.remainingVideos);
    case SleepTimerMode.endOfQueue:
      return locals.sleepEndOfQueue;
    case SleepTimerMode.videoTimestamp:
      return locals.sleepStopAtTime(
        SleepTimerController.formatCompactDuration(controller.targetTimestamp),
      );
  }
}

enum _SleepFlowTab { duration, clockTime, videos }

enum _VideoFlowKind { endOfVideo, videoCount, endOfQueue, videoTimestamp }

/// Multi-flow Auto Sleep / Stop Mode configuration sheet.
///
/// Supports:
///  * **Duration** — countdown presets (5m–2h) + custom hours/minutes, plus
///    "Watch time only" (pauses countdown whenever video pauses) and
///    "Finish current video".
///  * **Clock Time** — stop at an exact time of day (quick chips or time
///    picker, auto-rolling over to tomorrow if earlier than now).
///  * **Videos** — End of current video, After N videos (presets + stepper),
///    End of playback queue, or Stop at an exact video timestamp.
///  * **Stop Behavior** — Pause / Stop & exit player / Close app, smooth 10s
///    audio fade-out, and optional Autoplay shutoff.
class SleepTimerSheet extends StatefulWidget {
  const SleepTimerSheet({
    super.key,
    this.currentVideoId,
    this.currentPosition = Duration.zero,
    this.totalDuration = Duration.zero,
    this.isLive = false,
  });

  final String? currentVideoId;
  final Duration currentPosition;
  final Duration totalDuration;
  final bool isLive;

  static Future<void> show(
    BuildContext context, {
    String? currentVideoId,
    Duration currentPosition = Duration.zero,
    Duration totalDuration = Duration.zero,
    bool isLive = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SleepTimerSheet(
        currentVideoId: currentVideoId,
        currentPosition: currentPosition,
        totalDuration: totalDuration,
        isLive: isLive,
      ),
    );
  }

  @override
  State<SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends State<SleepTimerSheet> {
  static const _durationPresetsMinutes = [5, 10, 15, 30, 45, 60, 90, 120];
  static const _videoCountPresets = [2, 3, 5, 10];

  final _controller = SleepTimerController();

  late _SleepFlowTab _tab;
  late int _selectedMinutes;
  late TimeOfDay _selectedClockTime;
  late _VideoFlowKind _videoFlowKind;
  late int _selectedVideoCount;
  late int _selectedTimestampSeconds;

  late SleepStopAction _action;
  late bool _fadeOutAudio;
  late bool _finishCurrentVideo;
  late bool _onlyWhilePlaying;
  late bool _disableAutoplayOnTrigger;

  bool get _supportsTimestamp =>
      widget.currentVideoId != null &&
      widget.currentVideoId!.isNotEmpty &&
      !widget.isLive &&
      widget.totalDuration.inSeconds > 15;

  @override
  void initState() {
    super.initState();
    _action = _controller.action;
    _fadeOutAudio = _controller.fadeOutAudio;
    _finishCurrentVideo = _controller.finishCurrentVideo;
    _onlyWhilePlaying = _controller.onlyWhilePlaying;
    _disableAutoplayOnTrigger = _controller.disableAutoplayOnTrigger;

    _selectedMinutes = 30;
    final defaultClock = DateTime.now().add(const Duration(minutes: 30));
    _selectedClockTime = TimeOfDay.fromDateTime(defaultClock);
    _videoFlowKind = _VideoFlowKind.endOfVideo;
    _selectedVideoCount = 3;

    final maxSec = widget.totalDuration.inSeconds;
    final defaultTarget = _supportsTimestamp
        ? (widget.currentPosition.inSeconds + 300).clamp(
            (widget.currentPosition.inSeconds + 10).clamp(1, maxSec),
            maxSec,
          )
        : 0;
    _selectedTimestampSeconds = defaultTarget;

    // Pre-select the currently active mode when reopening the sheet.
    switch (_controller.mode) {
      case SleepTimerMode.countdown:
        _tab = _SleepFlowTab.duration;
        final mins = (_controller.remainingDuration.inSeconds / 60).ceil();
        if (mins > 0) _selectedMinutes = mins;
        break;
      case SleepTimerMode.scheduledTime:
        _tab = _SleepFlowTab.clockTime;
        if (_controller.targetDateTime != null) {
          _selectedClockTime =
              TimeOfDay.fromDateTime(_controller.targetDateTime!);
        }
        break;
      case SleepTimerMode.endOfVideo:
        _tab = _SleepFlowTab.videos;
        _videoFlowKind = _VideoFlowKind.endOfVideo;
        break;
      case SleepTimerMode.videoCount:
        _tab = _SleepFlowTab.videos;
        _videoFlowKind = _VideoFlowKind.videoCount;
        _selectedVideoCount = _controller.remainingVideos.clamp(1, 99);
        break;
      case SleepTimerMode.endOfQueue:
        _tab = _SleepFlowTab.videos;
        _videoFlowKind = _VideoFlowKind.endOfQueue;
        break;
      case SleepTimerMode.videoTimestamp:
        _tab = _SleepFlowTab.videos;
        _videoFlowKind = _supportsTimestamp
            ? _VideoFlowKind.videoTimestamp
            : _VideoFlowKind.endOfVideo;
        if (_supportsTimestamp) {
          _selectedTimestampSeconds = _controller.targetTimestamp.inSeconds
              .clamp(1, widget.totalDuration.inSeconds);
        }
        break;
      case null:
        _tab = _SleepFlowTab.duration;
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([_controller, PlaybackQueue()]),
      builder: (context, _) {
        final isActive = _controller.isActive;
        return DraggableScrollableSheet(
          initialChildSize: isActive ? 0.84 : 0.76,
          minChildSize: 0.48,
          maxChildSize: 0.94,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
                border: Border(
                  top: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(top: 10, bottom: 8),
                        decoration: BoxDecoration(
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                          borderRadius: AppRadius.borderFull,
                        ),
                      ),
                    ),
                    // Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 12, 10),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? scheme.primary.withValues(alpha: 0.18)
                                  : scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              isActive
                                  ? CupertinoIcons.moon_fill
                                  : CupertinoIcons.moon,
                              size: 18,
                              color: isActive
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  locals.autoSleepMode,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  sleepTimerStatusLabel(context, _controller),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: isActive
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    fontWeight: isActive
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              CupertinoIcons.xmark,
                              size: 20,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: scheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                    // Scrollable body
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        children: [
                          if (isActive) ...[
                            _buildActiveStatusCard(context),
                            const SizedBox(height: 16),
                          ],
                          _buildModeSelector(context),
                          const SizedBox(height: 14),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: switch (_tab) {
                              _SleepFlowTab.duration =>
                                _buildDurationFlow(context),
                              _SleepFlowTab.clockTime =>
                                _buildClockTimeFlow(context),
                              _SleepFlowTab.videos => _buildVideosFlow(context),
                            },
                          ),
                          const SizedBox(height: 16),
                          _buildBehaviorSection(context),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                    // Bottom CTA bar
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        border: Border(
                          top: BorderSide(
                            color: scheme.outlineVariant.withValues(alpha: 0.28),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (isActive) ...[
                            OutlinedButton(
                              onPressed: _turnOff,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: scheme.error,
                                side: BorderSide(
                                  color: scheme.error.withValues(alpha: 0.45),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.borderMd,
                                ),
                              ),
                              child: Text(
                                locals.sleepTurnOff,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _applyAndClose,
                              icon: const Icon(
                                CupertinoIcons.moon_zzz_fill,
                                size: 18,
                              ),
                              label: Text(
                                '${isActive ? locals.sleepUpdateButton : locals.sleepStartButton} • ${_pendingSummary(context)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.borderMd,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildActiveStatusCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);
    final progress = _controller.progress;
    final mode = _controller.mode!;
    final isVideoCountMode = mode == SleepTimerMode.endOfVideo ||
        mode == SleepTimerMode.videoCount;

    final tags = <String>[
      _actionLabel(locals, _controller.action),
      if (_controller.fadeOutAudio) locals.sleepFadeOutAudio,
      if (_controller.finishCurrentVideo &&
          (mode == SleepTimerMode.countdown ||
              mode == SleepTimerMode.scheduledTime))
        locals.sleepFinishCurrentVideo,
      if (_controller.onlyWhilePlaying && mode == SleepTimerMode.countdown)
        locals.sleepWatchTimeOnly,
      if (_controller.disableAutoplayOnTrigger) locals.autoplayOff,
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: AppRadius.borderLg,
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.moon_zzz_fill,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  sleepTimerStatusLabel(context, _controller),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (_controller.isPausedWaitingForPlayback)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: AppRadius.borderFull,
                  ),
                  child: Text(
                    locals.sleepPausedWaiting,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tags.join(' • '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: AppRadius.borderFull,
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: scheme.onSurface.withValues(alpha: 0.12),
                color: scheme.primary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (isVideoCountMode) ...[
                _QuickChipButton(
                  label: '+1 video',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _controller.extendVideos(1);
                  },
                ),
                _QuickChipButton(
                  label: '+3 videos',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _controller.extendVideos(3);
                  },
                ),
              ] else if (mode != SleepTimerMode.endOfQueue) ...[
                _QuickChipButton(
                  label: '+5 min',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _controller.extend(const Duration(minutes: 5));
                  },
                ),
                _QuickChipButton(
                  label: '+15 min',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _controller.extend(const Duration(minutes: 15));
                  },
                ),
              ],
              _QuickChipButton(
                label: locals.sleepTurnOff,
                isDestructive: true,
                onTap: _turnOff,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locals = S.of(context);

    Widget buildTab(_SleepFlowTab tab, IconData icon, String label) {
      final selected = _tab == tab;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _tab = tab);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : Colors.transparent,
              borderRadius: AppRadius.borderMd,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color:
                          selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: AppRadius.borderLg,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          buildTab(_SleepFlowTab.duration, CupertinoIcons.timer,
              locals.sleepModeDuration),
          buildTab(_SleepFlowTab.clockTime, CupertinoIcons.clock,
              locals.sleepModeClockTime),
          buildTab(_SleepFlowTab.videos, CupertinoIcons.play_rectangle,
              locals.sleepModeVideos),
        ],
      ),
    );
  }

  Widget _buildDurationFlow(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locals = S.of(context);
    final isCustomSelected =
        !_durationPresetsMinutes.contains(_selectedMinutes);

    return Column(
      key: const ValueKey('flow-duration'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mins in _durationPresetsMinutes)
              _ChoicePill(
                label: _formatPresetMinutes(mins),
                selected: _selectedMinutes == mins,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedMinutes = mins);
                },
              ),
            _ChoicePill(
              label: isCustomSelected
                  ? '${locals.sleepTimerCustom} (${_formatPresetMinutes(_selectedMinutes)})'
                  : '${locals.sleepTimerCustom}…',
              icon: CupertinoIcons.slider_horizontal_3,
              selected: isCustomSelected,
              onTap: _pickCustomDuration,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: AppRadius.borderLg,
          ),
          child: Column(
            children: [
              _OptionSwitchRow(
                icon: CupertinoIcons.play_circle,
                title: locals.sleepWatchTimeOnly,
                subtitle: locals.sleepWatchTimeOnlySubtitle,
                value: _onlyWhilePlaying,
                onChanged: (v) => setState(() => _onlyWhilePlaying = v),
              ),
              Divider(
                height: 1,
                indent: 48,
                color: scheme.outlineVariant.withValues(alpha: 0.25),
              ),
              _OptionSwitchRow(
                icon: CupertinoIcons.checkmark_circle,
                title: locals.sleepFinishCurrentVideo,
                subtitle: locals.sleepFinishCurrentVideoSubtitle,
                value: _finishCurrentVideo,
                onChanged: (v) => setState(() => _finishCurrentVideo = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClockTimeFlow(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);
    final now = DateTime.now();
    final target = _resolvedClockTarget(now, _selectedClockTime);
    final diff = target.difference(now);
    final isTomorrow = target.day != now.day ||
        target.month != now.month ||
        target.year != now.year;
    final formattedTime =
        MaterialLocalizations.of(context).formatTimeOfDay(_selectedClockTime);

    final nextHour = DateTime(now.year, now.month, now.day, now.hour)
        .add(const Duration(hours: 1));
    final plus30 = now.add(const Duration(minutes: 30));

    final presets = <(String, TimeOfDay)>[
      ('+30m', TimeOfDay.fromDateTime(plus30)),
      (locals.sleepNextHour, TimeOfDay.fromDateTime(nextHour)),
      (
        MaterialLocalizations.of(context)
            .formatTimeOfDay(const TimeOfDay(hour: 22, minute: 0)),
        const TimeOfDay(hour: 22, minute: 0),
      ),
      (
        MaterialLocalizations.of(context)
            .formatTimeOfDay(const TimeOfDay(hour: 23, minute: 0)),
        const TimeOfDay(hour: 23, minute: 0),
      ),
      (
        MaterialLocalizations.of(context)
            .formatTimeOfDay(const TimeOfDay(hour: 23, minute: 30)),
        const TimeOfDay(hour: 23, minute: 30),
      ),
      (
        MaterialLocalizations.of(context)
            .formatTimeOfDay(const TimeOfDay(hour: 0, minute: 0)),
        const TimeOfDay(hour: 0, minute: 0),
      ),
      (
        MaterialLocalizations.of(context)
            .formatTimeOfDay(const TimeOfDay(hour: 1, minute: 0)),
        const TimeOfDay(hour: 1, minute: 0),
      ),
    ];

    return Column(
      key: const ValueKey('flow-clock'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Clock preview & picker trigger card
        Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: AppRadius.borderLg,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _pickClockTime,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formattedTime,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${isTomorrow ? locals.sleepTomorrow : locals.sleepToday} • ${_formatDurationWords(diff)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _pickClockTime,
                    icon: const Icon(CupertinoIcons.clock, size: 16),
                    label: Text(locals.sleepPickTime),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in presets)
              _ChoicePill(
                label: preset.$1,
                selected: _selectedClockTime.hour == preset.$2.hour &&
                    _selectedClockTime.minute == preset.$2.minute,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedClockTime = preset.$2);
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: AppRadius.borderLg,
          ),
          child: _OptionSwitchRow(
            icon: CupertinoIcons.checkmark_circle,
            title: locals.sleepFinishCurrentVideo,
            subtitle: locals.sleepFinishCurrentVideoSubtitle,
            value: _finishCurrentVideo,
            onChanged: (v) => setState(() => _finishCurrentVideo = v),
          ),
        ),
      ],
    );
  }

  Widget _buildVideosFlow(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);
    final queueCount = PlaybackQueue().queue.length;

    final maxTs = widget.totalDuration.inSeconds;
    final minTs =
        (widget.currentPosition.inSeconds + 5).clamp(0, maxTs > 0 ? maxTs : 1);
    final clampedTs = _selectedTimestampSeconds.clamp(
      minTs,
      maxTs > minTs ? maxTs : minTs + 1,
    );

    return Column(
      key: const ValueKey('flow-videos'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelectableFlowCard(
          icon: CupertinoIcons.stop_circle,
          title: locals.sleepTimerEndOfVideo,
          subtitle: locals.sleepFinishCurrentVideoSubtitle,
          selected: _videoFlowKind == _VideoFlowKind.endOfVideo,
          onTap: () =>
              setState(() => _videoFlowKind = _VideoFlowKind.endOfVideo),
        ),
        const SizedBox(height: 8),
        _SelectableFlowCard(
          icon: CupertinoIcons.play_rectangle_fill,
          title: locals.sleepAfterVideos(_selectedVideoCount),
          subtitle: locals.sleepVideosLeft(_selectedVideoCount),
          selected: _videoFlowKind == _VideoFlowKind.videoCount,
          onTap: () =>
              setState(() => _videoFlowKind = _VideoFlowKind.videoCount),
          expandedBody: _videoFlowKind == _VideoFlowKind.videoCount
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final count in _videoCountPresets)
                                _ChoicePill(
                                  label: '$count',
                                  selected: _selectedVideoCount == count,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(
                                        () => _selectedVideoCount = count);
                                  },
                                ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _StepperButton(
                              icon: CupertinoIcons.minus,
                              onTap: _selectedVideoCount > 1
                                  ? () => setState(() => _selectedVideoCount--)
                                  : null,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                '$_selectedVideoCount',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                            _StepperButton(
                              icon: CupertinoIcons.plus,
                              onTap: _selectedVideoCount < 99
                                  ? () => setState(() => _selectedVideoCount++)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                )
              : null,
        ),
        const SizedBox(height: 8),
        _SelectableFlowCard(
          icon: Icons.queue_music_rounded,
          title: locals.sleepEndOfQueue,
          subtitle: queueCount > 0
              ? '${locals.sleepEndOfQueueSubtitle} ($queueCount)'
              : locals.sleepEndOfQueueSubtitle,
          selected: _videoFlowKind == _VideoFlowKind.endOfQueue,
          onTap: () =>
              setState(() => _videoFlowKind = _VideoFlowKind.endOfQueue),
        ),
        if (_supportsTimestamp && maxTs > minTs) ...[
          const SizedBox(height: 8),
          _SelectableFlowCard(
            icon: CupertinoIcons.flag_fill,
            title: locals.sleepAtTimestamp,
            subtitle:
                '${SleepTimerController.formatCompactDuration(Duration(seconds: clampedTs))} / ${SleepTimerController.formatCompactDuration(widget.totalDuration)}',
            selected: _videoFlowKind == _VideoFlowKind.videoTimestamp,
            onTap: () =>
                setState(() => _videoFlowKind = _VideoFlowKind.videoTimestamp),
            expandedBody: _videoFlowKind == _VideoFlowKind.videoTimestamp
                ? Column(
                    children: [
                      const SizedBox(height: 6),
                      Slider(
                        min: minTs.toDouble(),
                        max: maxTs.toDouble(),
                        value: clampedTs.toDouble(),
                        onChanged: (v) => setState(
                            () => _selectedTimestampSeconds = v.round()),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _QuickChipButton(
                            label: '-1 min',
                            onTap: () => setState(() {
                              _selectedTimestampSeconds =
                                  (clampedTs - 60).clamp(minTs, maxTs);
                            }),
                          ),
                          Text(
                            locals.sleepStopAtTime(
                              SleepTimerController.formatCompactDuration(
                                Duration(seconds: clampedTs),
                              ),
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          _QuickChipButton(
                            label: '+1 min',
                            onTap: () => setState(() {
                              _selectedTimestampSeconds =
                                  (clampedTs + 60).clamp(minTs, maxTs);
                            }),
                          ),
                        ],
                      ),
                    ],
                  )
                : null,
          ),
        ],
      ],
    );
  }

  Widget _buildBehaviorSection(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            locals.sleepActionHeader,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ChoicePill(
              icon: CupertinoIcons.pause_circle,
              label: locals.sleepActionPause,
              selected: _action == SleepStopAction.pause,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _action = SleepStopAction.pause);
              },
            ),
            _ChoicePill(
              icon: CupertinoIcons.xmark_circle,
              label: locals.sleepActionStopExit,
              selected: _action == SleepStopAction.stopAndExitPlayer,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _action = SleepStopAction.stopAndExitPlayer);
              },
            ),
            _ChoicePill(
              icon: CupertinoIcons.power,
              label: locals.sleepActionCloseApp,
              selected: _action == SleepStopAction.pauseAndCloseApp,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _action = SleepStopAction.pauseAndCloseApp);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: AppRadius.borderLg,
          ),
          child: Column(
            children: [
              _OptionSwitchRow(
                icon: CupertinoIcons.speaker_1,
                title: locals.sleepFadeOutAudio,
                subtitle: locals.sleepFadeOutAudioSubtitle,
                value: _fadeOutAudio,
                onChanged: (v) => setState(() => _fadeOutAudio = v),
              ),
              Divider(
                height: 1,
                indent: 48,
                color: scheme.outlineVariant.withValues(alpha: 0.25),
              ),
              _OptionSwitchRow(
                icon: CupertinoIcons.play_circle,
                title: locals.sleepDisableAutoplay,
                subtitle: locals.sleepDisableAutoplaySubtitle,
                value: _disableAutoplayOnTrigger,
                onChanged: (v) => setState(() => _disableAutoplayOnTrigger = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickClockTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedClockTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedClockTime = picked);
    }
  }

  Future<void> _pickCustomDuration() async {
    final locals = S.of(context);
    final initialHours = _selectedMinutes ~/ 60;
    final initialMins = _selectedMinutes % 60;
    final hoursController = TextEditingController(
      text: initialHours > 0 ? '$initialHours' : '',
    );
    final minsController = TextEditingController(
      text: initialMins > 0 ? '$initialMins' : (initialHours == 0 ? '20' : '0'),
    );

    final totalMinutes = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(locals.sleepTimerCustomTitle),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: hoursController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: locals.sleepHours,
                  hintText: '0',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: minsController,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: locals.sleepMinutes,
                  hintText: '20',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(locals.cancel),
          ),
          FilledButton(
            onPressed: () {
              final h = (int.tryParse(hoursController.text.trim()) ?? 0)
                  .clamp(0, 12);
              final m = (int.tryParse(minsController.text.trim()) ?? 0)
                  .clamp(0, 599);
              final total = (h * 60 + m).clamp(0, 720);
              Navigator.of(ctx).pop(total);
            },
            child: Text(locals.sleepTimerSet),
          ),
        ],
      ),
    );

    hoursController.dispose();
    minsController.dispose();

    if (totalMinutes != null && totalMinutes > 0 && mounted) {
      setState(() => _selectedMinutes = totalMinutes);
    }
  }

  void _applyAndClose() {
    HapticFeedback.mediumImpact();
    switch (_tab) {
      case _SleepFlowTab.duration:
        _controller.startCountdown(
          duration: Duration(minutes: _selectedMinutes),
          action: _action,
          fadeOutAudio: _fadeOutAudio,
          finishCurrentVideo: _finishCurrentVideo,
          onlyWhilePlaying: _onlyWhilePlaying,
          disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
        );
        break;
      case _SleepFlowTab.clockTime:
        _controller.startScheduledTime(
          timeOfDay: _selectedClockTime,
          action: _action,
          fadeOutAudio: _fadeOutAudio,
          finishCurrentVideo: _finishCurrentVideo,
          disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
        );
        break;
      case _SleepFlowTab.videos:
        switch (_videoFlowKind) {
          case _VideoFlowKind.endOfVideo:
            _controller.startEndOfVideo(
              action: _action,
              fadeOutAudio: _fadeOutAudio,
              disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
            );
            break;
          case _VideoFlowKind.videoCount:
            _controller.startVideoCount(
              videoCount: _selectedVideoCount,
              action: _action,
              fadeOutAudio: _fadeOutAudio,
              disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
            );
            break;
          case _VideoFlowKind.endOfQueue:
            _controller.startEndOfQueue(
              action: _action,
              fadeOutAudio: _fadeOutAudio,
              disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
            );
            break;
          case _VideoFlowKind.videoTimestamp:
            if (_supportsTimestamp) {
              _controller.startVideoTimestamp(
                videoId: widget.currentVideoId!,
                targetTimestamp: Duration(seconds: _selectedTimestampSeconds),
                currentPosition: widget.currentPosition,
                action: _action,
                fadeOutAudio: _fadeOutAudio,
                disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
              );
            } else {
              _controller.startEndOfVideo(
                action: _action,
                fadeOutAudio: _fadeOutAudio,
                disableAutoplayOnTrigger: _disableAutoplayOnTrigger,
              );
            }
            break;
        }
        break;
    }

    final summary = sleepTimerStatusLabel(context, _controller);
    final locals = S.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(locals.sleepActivated(summary)),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _turnOff() {
    HapticFeedback.selectionClick();
    _controller.cancel();
    final locals = S.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(locals.sleepCancelled),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _pendingSummary(BuildContext context) {
    final locals = S.of(context);
    switch (_tab) {
      case _SleepFlowTab.duration:
        return _formatPresetMinutes(_selectedMinutes);
      case _SleepFlowTab.clockTime:
        return MaterialLocalizations.of(context)
            .formatTimeOfDay(_selectedClockTime);
      case _SleepFlowTab.videos:
        switch (_videoFlowKind) {
          case _VideoFlowKind.endOfVideo:
            return locals.sleepTimerEndOfVideo;
          case _VideoFlowKind.videoCount:
            return locals.sleepAfterVideos(_selectedVideoCount);
          case _VideoFlowKind.endOfQueue:
            return locals.sleepEndOfQueue;
          case _VideoFlowKind.videoTimestamp:
            return SleepTimerController.formatCompactDuration(
              Duration(seconds: _selectedTimestampSeconds),
            );
        }
    }
  }

  String _actionLabel(S locals, SleepStopAction action) {
    switch (action) {
      case SleepStopAction.pause:
        return locals.sleepActionPause;
      case SleepStopAction.stopAndExitPlayer:
        return locals.sleepActionStopExit;
      case SleepStopAction.pauseAndCloseApp:
        return locals.sleepActionCloseApp;
    }
  }

  static String _formatPresetMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m == 0) return '${h}h';
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  static String _formatDurationWords(Duration diff) {
    final totalMin = (diff.inSeconds / 60).ceil().clamp(1, 1440);
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h > 0 && m > 0) return 'in ${h}h ${m}m';
    if (h > 0) return 'in ${h}h';
    return 'in ${m}m';
  }

  static DateTime _resolvedClockTarget(DateTime now, TimeOfDay tod) {
    var target = DateTime(now.year, now.month, now.day, tod.hour, tod.minute);
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    return target;
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.18)
          : scheme.surfaceContainerHigh,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? scheme.primary
              : scheme.outlineVariant.withValues(alpha: 0.35),
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? scheme.primary : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChipButton extends StatelessWidget {
  const _QuickChipButton({
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = isDestructive ? scheme.error : scheme.onSurface;
    return Material(
      color: isDestructive
          ? scheme.error.withValues(alpha: 0.14)
          : scheme.surfaceContainerHighest,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectableFlowCard extends StatelessWidget {
  const _SelectableFlowCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.expandedBody,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? expandedBody;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.12)
          : scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.borderLg,
        side: BorderSide(
          color: selected
              ? scheme.primary
              : scheme.outlineVariant.withValues(alpha: 0.3),
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: selected ? scheme.primary : scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.circle,
                    size: 20,
                    color: selected
                        ? scheme.primary
                        : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ],
              ),
              if (expandedBody != null) expandedBody!,
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionSwitchRow extends StatelessWidget {
  const _OptionSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          children: [
            Icon(icon, size: 19, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: value,
              onChanged: (v) {
                HapticFeedback.selectionClick();
                onChanged(v);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(
            icon,
            size: 15,
            color: onTap == null
                ? scheme.onSurfaceVariant.withValues(alpha: 0.35)
                : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}
