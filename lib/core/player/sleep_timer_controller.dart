import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/core/services/exoplayer_notification_bridge.dart';

/// All supported Auto Sleep / Stop trigger modes.
enum SleepTimerMode {
  /// Stop after a countdown duration (either wall-clock or active watch time).
  countdown,

  /// Stop at a specific clock time of day (e.g. 23:30 / 11:30 PM).
  scheduledTime,

  /// Stop when the currently playing video finishes.
  endOfVideo,

  /// Stop after [remainingVideos] videos finish playing.
  videoCount,

  /// Stop when all upcoming items in the playback queue finish.
  endOfQueue,

  /// Stop when the current video reaches a target timestamp.
  videoTimestamp,
}

/// Action executed when the Auto Sleep / Stop condition triggers.
enum SleepStopAction {
  /// Pause playback and keep the player open.
  pause,

  /// Stop playback, clear media session, and leave the player screen.
  stopAndExitPlayer,

  /// Stop playback, clear media session, and close/minimize the app.
  pauseAndCloseApp,
}

/// Snapshot describing a fired sleep event for UI notifications/listeners.
class SleepTriggerEvent {
  const SleepTriggerEvent({
    required this.mode,
    required this.action,
    required this.disableAutoplay,
    required this.triggeredAt,
  });

  final SleepTimerMode mode;
  final SleepStopAction action;
  final bool disableAutoplay;
  final DateTime triggeredAt;
}

/// Global Auto Sleep / Stop Mode controller.
///
/// Lives at app scope so active timers survive fullscreen transitions,
/// queue/autoplay video switches, Picture-in-Picture, and navigation.
class SleepTimerController extends ChangeNotifier {
  static final SleepTimerController _instance =
      SleepTimerController._internal();
  factory SleepTimerController() => _instance;
  SleepTimerController._internal();

  static const int fadeOutDurationSeconds = 10;

  @visibleForTesting
  DateTime Function() nowProvider = DateTime.now;

  @visibleForTesting
  Future<void> Function(double volume)? volumeSetterOverride;

  @visibleForTesting
  Future<void> Function(SleepStopAction action)? stopExecutorOverride;

  @visibleForTesting
  bool Function()? isPlayingOverride;

  Timer? _ticker;
  SleepTimerMode? _mode;
  SleepStopAction _action = SleepStopAction.pause;
  bool _fadeOutAudio = true;
  bool _finishCurrentVideo = false;
  bool _onlyWhilePlaying = false;
  bool _disableAutoplayOnTrigger = false;

  // Duration / countdown state
  Duration _totalDuration = Duration.zero;
  Duration _remainingDuration = Duration.zero;

  // Clock time state
  DateTime? _targetDateTime;

  // Video count state
  int _totalVideos = 0;
  int _remainingVideos = 0;

  // Video timestamp state
  String? _targetVideoId;
  Duration _targetTimestamp = Duration.zero;
  Duration _lastReportedPosition = Duration.zero;
  Duration _lastReportedDuration = Duration.zero;
  bool _isPlaybackPlaying = false;

  // Deferred stop state (when time expired with finishCurrentVideo = true)
  bool _awaitingVideoEnd = false;
  bool _isFadingOut = false;
  double _currentFadeVolume = 1.0;

  // Trigger counter & event stream for UI banners/listeners
  SleepTriggerEvent? _lastTriggerEvent;
  int _triggerGeneration = 0;
  String? _lastCompletedVideoId;
  DateTime? _lastCompletedAt;

  // Optional player-level hooks (pause/exit/disable autoplay)
  final Set<Future<void> Function(SleepTriggerEvent event)> _triggerHandlers =
      {};

  // Public getters
  bool get isActive => _mode != null;
  SleepTimerMode? get mode => _mode;
  SleepStopAction get action => _action;
  bool get fadeOutAudio => _fadeOutAudio;
  bool get finishCurrentVideo => _finishCurrentVideo;
  bool get onlyWhilePlaying => _onlyWhilePlaying;
  bool get disableAutoplayOnTrigger => _disableAutoplayOnTrigger;

  Duration get totalDuration => _totalDuration;
  Duration get remainingDuration => _remainingDuration;
  DateTime? get targetDateTime => _targetDateTime;
  int get totalVideos => _totalVideos;
  int get remainingVideos => _remainingVideos;
  String? get targetVideoId => _targetVideoId;
  Duration get targetTimestamp => _targetTimestamp;
  bool get awaitingVideoEnd => _awaitingVideoEnd;
  bool get isFadingOut => _isFadingOut;
  double get currentFadeVolume => _currentFadeVolume;
  SleepTriggerEvent? get lastTriggerEvent => _lastTriggerEvent;
  int get triggerGeneration => _triggerGeneration;
  bool get isPausedWaitingForPlayback =>
      isActive &&
      _mode == SleepTimerMode.countdown &&
      _onlyWhilePlaying &&
      !_awaitingVideoEnd &&
      !_isCurrentlyPlaying;

  bool get _isCurrentlyPlaying {
    final override = isPlayingOverride;
    if (override != null) return _isPlaybackPlaying || override();
    return _isPlaybackPlaying || GlobalPlayerController().isPlaying;
  }

  /// Remaining time until trigger for time-based modes (`countdown`,
  /// `scheduledTime`, `videoTimestamp`), or `null` for video/queue count modes.
  Duration? get effectiveRemainingTime {
    final m = _mode;
    if (m == null) return null;
    if (_awaitingVideoEnd) {
      if (_lastReportedDuration > Duration.zero &&
          _lastReportedDuration > _lastReportedPosition) {
        return _lastReportedDuration - _lastReportedPosition;
      }
      return Duration.zero;
    }
    switch (m) {
      case SleepTimerMode.countdown:
        return _remainingDuration;
      case SleepTimerMode.scheduledTime:
        final target = _targetDateTime;
        if (target == null) return null;
        final diff = target.difference(nowProvider());
        return diff.isNegative ? Duration.zero : diff;
      case SleepTimerMode.videoTimestamp:
        final diff = _targetTimestamp - _lastReportedPosition;
        return diff.isNegative ? Duration.zero : diff;
      case SleepTimerMode.endOfVideo:
      case SleepTimerMode.videoCount:
      case SleepTimerMode.endOfQueue:
        return null;
    }
  }

  /// True during the last 10 seconds before an automatic stop.
  bool get isEndingSoon {
    if (!isActive || _awaitingVideoEnd) return false;
    final rem = effectiveRemainingTime;
    if (rem == null) return false;
    return rem.inSeconds > 0 && rem.inSeconds <= fadeOutDurationSeconds;
  }

  /// Normalized progress [0.0..1.0] elapsed for UI progress indicators.
  double? get progress {
    final m = _mode;
    if (m == null) return null;
    if (_awaitingVideoEnd) return 1.0;
    switch (m) {
      case SleepTimerMode.countdown:
        if (_totalDuration.inSeconds <= 0) return 0.0;
        final elapsed =
            _totalDuration.inSeconds - _remainingDuration.inSeconds;
        return (elapsed / _totalDuration.inSeconds).clamp(0.0, 1.0);
      case SleepTimerMode.scheduledTime:
        if (_totalDuration.inSeconds <= 0) return 0.0;
        final rem = effectiveRemainingTime ?? Duration.zero;
        final elapsed = _totalDuration.inSeconds - rem.inSeconds;
        return (elapsed / _totalDuration.inSeconds).clamp(0.0, 1.0);
      case SleepTimerMode.videoCount:
        if (_totalVideos <= 0) return 0.0;
        final done = _totalVideos - _remainingVideos;
        return (done / _totalVideos).clamp(0.0, 1.0);
      case SleepTimerMode.videoTimestamp:
        if (_targetTimestamp.inSeconds <= 0) return 0.0;
        return (_lastReportedPosition.inSeconds / _targetTimestamp.inSeconds)
            .clamp(0.0, 1.0);
      case SleepTimerMode.endOfVideo:
        if (_lastReportedDuration.inSeconds <= 0) return null;
        return (_lastReportedPosition.inSeconds /
                _lastReportedDuration.inSeconds)
            .clamp(0.0, 1.0);
      case SleepTimerMode.endOfQueue:
        return null;
    }
  }

  /// Compact badge label for player top-bar & app-bar chips (e.g. `14:32`, `2v`, `23:30`).
  String get compactBadgeLabel {
    final m = _mode;
    if (m == null) return '';
    if (_awaitingVideoEnd) return 'End';
    switch (m) {
      case SleepTimerMode.countdown:
        return formatCompactDuration(_remainingDuration);
      case SleepTimerMode.scheduledTime:
        final rem = effectiveRemainingTime ?? Duration.zero;
        if (rem.inMinutes < 60) {
          return formatCompactDuration(rem);
        }
        final target = _targetDateTime;
        if (target == null) return '';
        return formatClock24(target);
      case SleepTimerMode.endOfVideo:
        return 'End';
      case SleepTimerMode.videoCount:
        return '${_remainingVideos}v';
      case SleepTimerMode.endOfQueue:
        return 'Queue';
      case SleepTimerMode.videoTimestamp:
        return formatCompactDuration(_targetTimestamp);
    }
  }

  void registerTriggerHandler(
      Future<void> Function(SleepTriggerEvent event) handler) {
    _triggerHandlers.add(handler);
  }

  void unregisterTriggerHandler(
      Future<void> Function(SleepTriggerEvent event) handler) {
    _triggerHandlers.remove(handler);
  }

  /// Start a duration-based countdown timer.
  ///
  /// When [onlyWhilePlaying] is `true`, the timer tracks active playback
  /// watch time and pauses whenever the video pauses.
  void startCountdown({
    required Duration duration,
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool finishCurrentVideo = false,
    bool onlyWhilePlaying = false,
    bool disableAutoplayOnTrigger = false,
  }) {
    if (duration <= Duration.zero) {
      cancel();
      return;
    }
    _resetInternal(restoreVolume: true);
    _mode = SleepTimerMode.countdown;
    _action = action;
    _fadeOutAudio = fadeOutAudio;
    _finishCurrentVideo = finishCurrentVideo;
    _onlyWhilePlaying = onlyWhilePlaying;
    _disableAutoplayOnTrigger = disableAutoplayOnTrigger;
    _totalDuration = duration;
    _remainingDuration = duration;
    _startTicker();
    notifyListeners();
  }

  /// Start a clock-time based auto stop at [timeOfDay] (today if ahead,
  /// otherwise tomorrow).
  void startScheduledTime({
    required TimeOfDay timeOfDay,
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool finishCurrentVideo = false,
    bool disableAutoplayOnTrigger = false,
  }) {
    final now = nowProvider();
    var target = DateTime(
      now.year,
      now.month,
      now.day,
      timeOfDay.hour,
      timeOfDay.minute,
    );
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    startScheduledDateTime(
      targetDateTime: target,
      action: action,
      fadeOutAudio: fadeOutAudio,
      finishCurrentVideo: finishCurrentVideo,
      disableAutoplayOnTrigger: disableAutoplayOnTrigger,
    );
  }

  /// Start a clock-time based auto stop at an explicit [targetDateTime].
  void startScheduledDateTime({
    required DateTime targetDateTime,
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool finishCurrentVideo = false,
    bool disableAutoplayOnTrigger = false,
  }) {
    final now = nowProvider();
    if (!targetDateTime.isAfter(now)) {
      cancel();
      return;
    }
    _resetInternal(restoreVolume: true);
    _mode = SleepTimerMode.scheduledTime;
    _action = action;
    _fadeOutAudio = fadeOutAudio;
    _finishCurrentVideo = finishCurrentVideo;
    _disableAutoplayOnTrigger = disableAutoplayOnTrigger;
    _targetDateTime = targetDateTime;
    _totalDuration = targetDateTime.difference(now);
    _remainingDuration = _totalDuration;
    _startTicker();
    notifyListeners();
  }

  /// Stop when the current video finishes playing.
  void startEndOfVideo({
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool disableAutoplayOnTrigger = false,
  }) {
    _resetInternal(restoreVolume: true);
    _mode = SleepTimerMode.endOfVideo;
    _action = action;
    _fadeOutAudio = fadeOutAudio;
    _disableAutoplayOnTrigger = disableAutoplayOnTrigger;
    notifyListeners();
  }

  /// Stop after [videoCount] videos finish playing.
  void startVideoCount({
    required int videoCount,
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool disableAutoplayOnTrigger = false,
  }) {
    if (videoCount <= 0) {
      cancel();
      return;
    }
    if (videoCount == 1) {
      startEndOfVideo(
        action: action,
        fadeOutAudio: fadeOutAudio,
        disableAutoplayOnTrigger: disableAutoplayOnTrigger,
      );
      return;
    }
    _resetInternal(restoreVolume: true);
    _mode = SleepTimerMode.videoCount;
    _action = action;
    _fadeOutAudio = fadeOutAudio;
    _disableAutoplayOnTrigger = disableAutoplayOnTrigger;
    _totalVideos = videoCount;
    _remainingVideos = videoCount;
    notifyListeners();
  }

  /// Stop after all upcoming items in the playback queue complete.
  void startEndOfQueue({
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool disableAutoplayOnTrigger = false,
  }) {
    _resetInternal(restoreVolume: true);
    _mode = SleepTimerMode.endOfQueue;
    _action = action;
    _fadeOutAudio = fadeOutAudio;
    _disableAutoplayOnTrigger = disableAutoplayOnTrigger;
    notifyListeners();
  }

  /// Stop when [videoId] reaches [targetTimestamp].
  void startVideoTimestamp({
    required String videoId,
    required Duration targetTimestamp,
    Duration currentPosition = Duration.zero,
    SleepStopAction action = SleepStopAction.pause,
    bool fadeOutAudio = true,
    bool disableAutoplayOnTrigger = false,
  }) {
    if (videoId.isEmpty || targetTimestamp <= Duration.zero) {
      cancel();
      return;
    }
    _resetInternal(restoreVolume: true);
    _mode = SleepTimerMode.videoTimestamp;
    _action = action;
    _fadeOutAudio = fadeOutAudio;
    _disableAutoplayOnTrigger = disableAutoplayOnTrigger;
    _targetVideoId = videoId;
    _targetTimestamp = targetTimestamp;
    _lastReportedPosition = currentPosition;
    notifyListeners();
  }

  /// Extend an active timer cleanly without losing behavior preferences.
  void extend(Duration extra) {
    final m = _mode;
    if (m == null || extra <= Duration.zero) return;
    _restoreVolumeIfNeeded();
    _awaitingVideoEnd = false;
    switch (m) {
      case SleepTimerMode.countdown:
        _remainingDuration += extra;
        _totalDuration += extra;
        if (_ticker == null) _startTicker();
        break;
      case SleepTimerMode.scheduledTime:
        final base = _targetDateTime ?? nowProvider();
        final nextTarget = base.isAfter(nowProvider())
            ? base.add(extra)
            : nowProvider().add(extra);
        _targetDateTime = nextTarget;
        _totalDuration = nextTarget.difference(nowProvider());
        _remainingDuration = _totalDuration;
        if (_ticker == null) _startTicker();
        break;
      case SleepTimerMode.videoTimestamp:
        _targetTimestamp += extra;
        break;
      case SleepTimerMode.endOfVideo:
      case SleepTimerMode.videoCount:
      case SleepTimerMode.endOfQueue:
        // Convert to countdown extension starting now.
        _mode = SleepTimerMode.countdown;
        _totalDuration = extra;
        _remainingDuration = extra;
        _startTicker();
        break;
    }
    notifyListeners();
  }

  /// Add extra videos when in `endOfVideo` or `videoCount` mode.
  void extendVideos(int extraVideos) {
    if (extraVideos <= 0 || !isActive) return;
    _restoreVolumeIfNeeded();
    if (_mode == SleepTimerMode.endOfVideo) {
      _mode = SleepTimerMode.videoCount;
      _totalVideos = 1 + extraVideos;
      _remainingVideos = 1 + extraVideos;
    } else if (_mode == SleepTimerMode.videoCount) {
      _totalVideos += extraVideos;
      _remainingVideos += extraVideos;
    }
    notifyListeners();
  }

  /// Cancel any active sleep timer and restore audio volume.
  void cancel() {
    if (!isActive && !_isFadingOut) return;
    _resetInternal(restoreVolume: true);
    notifyListeners();
  }

  /// Feed live playback progress from the video player.
  void reportPlaybackProgress({
    required String videoId,
    required Duration position,
    required Duration duration,
    required bool isPlaying,
  }) {
    _lastReportedPosition = position;
    _lastReportedDuration = duration;
    final playingChanged = _isPlaybackPlaying != isPlaying;
    _isPlaybackPlaying = isPlaying;

    if (!isActive) return;

    // If a video-timestamp target belonged to a different video, clear it.
    if (_mode == SleepTimerMode.videoTimestamp &&
        _targetVideoId != null &&
        _targetVideoId != videoId) {
      cancel();
      return;
    }

    // Check timestamp target reach & fade-out.
    if (_mode == SleepTimerMode.videoTimestamp && isPlaying) {
      final rem = _targetTimestamp - position;
      if (rem <= Duration.zero) {
        unawaited(_fireTrigger());
        return;
      }
      _applyFadeOutIfNeeded(rem);
      notifyListeners();
      return;
    }

    // Fade out at the end of a video when stopping on video end / awaiting end.
    final stoppingOnThisVideoEnd = _awaitingVideoEnd ||
        _mode == SleepTimerMode.endOfVideo ||
        (_mode == SleepTimerMode.videoCount && _remainingVideos <= 1);
    if (stoppingOnThisVideoEnd &&
        isPlaying &&
        duration > const Duration(seconds: 15)) {
      final rem = duration - position;
      if (rem > Duration.zero && rem.inSeconds <= fadeOutDurationSeconds) {
        _applyFadeOutIfNeeded(rem);
      }
    }

    if (playingChanged &&
        _mode == SleepTimerMode.countdown &&
        _onlyWhilePlaying) {
      notifyListeners();
    }
  }

  /// Called by the player right when the current video finishes.
  ///
  /// Returns `true` when playback MUST stop here (blocking autoplay / queue
  /// auto-advance).
  bool onVideoCompleted({
    required String videoId,
    required bool hasMoreInQueue,
  }) {
    if (!isActive) return false;

    // Guard against duplicate completion callbacks for the same video within 2s.
    final now = nowProvider();
    if (_lastCompletedVideoId == videoId &&
        _lastCompletedAt != null &&
        now.difference(_lastCompletedAt!) < const Duration(seconds: 2)) {
      return false;
    }
    _lastCompletedVideoId = videoId;
    _lastCompletedAt = now;

    if (_awaitingVideoEnd) {
      unawaited(_fireTrigger(alreadyEnded: true));
      return true;
    }

    switch (_mode!) {
      case SleepTimerMode.endOfVideo:
        unawaited(_fireTrigger(alreadyEnded: true));
        return true;

      case SleepTimerMode.videoCount:
        _remainingVideos = (_remainingVideos - 1).clamp(0, _totalVideos);
        if (_remainingVideos <= 0) {
          unawaited(_fireTrigger(alreadyEnded: true));
          return true;
        }
        notifyListeners();
        return false;

      case SleepTimerMode.endOfQueue:
        if (!hasMoreInQueue) {
          unawaited(_fireTrigger(alreadyEnded: true));
          return true;
        }
        return false;

      case SleepTimerMode.videoTimestamp:
        if (_targetVideoId == videoId) {
          cancel();
        }
        return false;

      case SleepTimerMode.countdown:
      case SleepTimerMode.scheduledTime:
        return false;
    }
  }

  @visibleForTesting
  void tickForTest() => _onTick();

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _onTick() {
    final m = _mode;
    if (m == null) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    if (_awaitingVideoEnd) return;

    if (m == SleepTimerMode.countdown) {
      if (_onlyWhilePlaying && !_isCurrentlyPlaying) {
        return;
      }
      final nextSeconds = _remainingDuration.inSeconds - 1;
      if (nextSeconds <= 0) {
        _remainingDuration = Duration.zero;
        _handleTimeExpired();
        return;
      }
      _remainingDuration = Duration(seconds: nextSeconds);
      if (!_finishCurrentVideo) {
        _applyFadeOutIfNeeded(_remainingDuration);
      }
      notifyListeners();
      return;
    }

    if (m == SleepTimerMode.scheduledTime) {
      final target = _targetDateTime;
      if (target == null) {
        cancel();
        return;
      }
      final rem = target.difference(nowProvider());
      if (rem <= Duration.zero) {
        _remainingDuration = Duration.zero;
        _handleTimeExpired();
        return;
      }
      _remainingDuration = rem;
      if (!_finishCurrentVideo) {
        _applyFadeOutIfNeeded(rem);
      }
      notifyListeners();
    }
  }

  void _handleTimeExpired() {
    if (_finishCurrentVideo && _isCurrentlyPlaying) {
      _awaitingVideoEnd = true;
      _ticker?.cancel();
      _ticker = null;
      _restoreVolumeIfNeeded();
      notifyListeners();
      return;
    }
    unawaited(_fireTrigger());
  }

  void _applyFadeOutIfNeeded(Duration remaining) {
    if (!_fadeOutAudio) return;
    final remSec = remaining.inSeconds;
    if (remSec <= 0 || remSec > fadeOutDurationSeconds) return;
    final ratio = (remSec / fadeOutDurationSeconds).clamp(0.05, 1.0);
    _isFadingOut = true;
    _currentFadeVolume = ratio;
    unawaited(_setPlayerVolume(ratio));
  }

  void _restoreVolumeIfNeeded() {
    if (!_isFadingOut && _currentFadeVolume >= 0.99) return;
    _isFadingOut = false;
    _currentFadeVolume = 1.0;
    unawaited(_setPlayerVolume(1.0));
  }

  Future<void> _setPlayerVolume(double volume) async {
    final override = volumeSetterOverride;
    if (override != null) {
      await override(volume);
      return;
    }
    await ExoPlayerNotificationBridge.instance.setVolume(volume);
  }

  Future<void> _fireTrigger({bool alreadyEnded = false}) async {
    final triggeredMode = _mode;
    if (triggeredMode == null) return;
    final triggeredAction = _action;
    final disableAutoplay = _disableAutoplayOnTrigger;
    final wasFading = _isFadingOut;

    _resetInternal(restoreVolume: false);

    final event = SleepTriggerEvent(
      mode: triggeredMode,
      action: triggeredAction,
      disableAutoplay: disableAutoplay,
      triggeredAt: nowProvider(),
    );
    _lastTriggerEvent = event;
    _triggerGeneration++;
    notifyListeners();

    // Execute stop/pause action.
    final customExecutor = stopExecutorOverride;
    if (customExecutor != null) {
      await customExecutor(triggeredAction);
    } else {
      await _executeDefaultAction(
        triggeredAction,
        alreadyEnded: alreadyEnded,
      );
    }

    // Restore player volume after pause/stop so the next manual play is audible.
    if (wasFading || _currentFadeVolume < 0.99) {
      _isFadingOut = false;
      _currentFadeVolume = 1.0;
      await _setPlayerVolume(1.0);
    }

    // Notify registered UI/player handlers (e.g. exit player route, toggle autoplay, show toast).
    for (final handler in List.of(_triggerHandlers)) {
      try {
        await handler(event);
      } catch (e) {
        debugPrint('[SleepTimerController] Handler error: $e');
      }
    }
  }

  Future<void> _executeDefaultAction(
    SleepStopAction action, {
    required bool alreadyEnded,
  }) async {
    try {
      switch (action) {
        case SleepStopAction.pause:
          if (!alreadyEnded) {
            await ExoPlayerNotificationBridge.instance.pause();
          }
          await GlobalPlayerController().pipService.setVideoPlaying(false);
          break;
        case SleepStopAction.stopAndExitPlayer:
          await GlobalPlayerController().stopAndClear();
          break;
        case SleepStopAction.pauseAndCloseApp:
          await GlobalPlayerController().stopAndClear();
          await SystemNavigator.pop();
          break;
      }
    } catch (e) {
      debugPrint('[SleepTimerController] Action execution error: $e');
    }
  }

  void _resetInternal({required bool restoreVolume}) {
    _ticker?.cancel();
    _ticker = null;
    _mode = null;
    _totalDuration = Duration.zero;
    _remainingDuration = Duration.zero;
    _targetDateTime = null;
    _totalVideos = 0;
    _remainingVideos = 0;
    _targetVideoId = null;
    _targetTimestamp = Duration.zero;
    _awaitingVideoEnd = false;
    if (restoreVolume) {
      _restoreVolumeIfNeeded();
    }
  }

  @visibleForTesting
  void resetForTest() {
    _resetInternal(restoreVolume: false);
    _action = SleepStopAction.pause;
    _fadeOutAudio = true;
    _finishCurrentVideo = false;
    _onlyWhilePlaying = false;
    _disableAutoplayOnTrigger = false;
    _lastReportedPosition = Duration.zero;
    _lastReportedDuration = Duration.zero;
    _isPlaybackPlaying = false;
    _isFadingOut = false;
    _currentFadeVolume = 1.0;
    _lastTriggerEvent = null;
    _triggerGeneration = 0;
    _lastCompletedVideoId = null;
    _lastCompletedAt = null;
    _triggerHandlers.clear();
    nowProvider = DateTime.now;
    volumeSetterOverride = null;
    stopExecutorOverride = null;
    isPlayingOverride = null;
    notifyListeners();
  }

  static String formatCompactDuration(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 86400 * 7);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  static String formatClock24(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
