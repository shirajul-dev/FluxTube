import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxtube/core/player/sleep_timer_controller.dart';

void main() {
  late SleepTimerController controller;
  late List<double> volumeChanges;
  late List<SleepStopAction> executedActions;
  late List<SleepTriggerEvent> receivedEvents;
  late DateTime fakeNow;

  setUp(() {
    controller = SleepTimerController();
    controller.resetForTest();
    volumeChanges = [];
    executedActions = [];
    receivedEvents = [];
    fakeNow = DateTime(2026, 12, 31, 22, 0, 0);

    controller.nowProvider = () => fakeNow;
    controller.volumeSetterOverride = (v) async => volumeChanges.add(v);
    controller.stopExecutorOverride = (a) async => executedActions.add(a);
    controller.isPlayingOverride = () => false;
    controller.registerTriggerHandler((e) async => receivedEvents.add(e));
  });

  tearDown(() {
    controller.resetForTest();
  });

  group('SleepTimerController countdown flow', () {
    test('ticks down, applies audio fade-out in final 10s, and triggers action',
        () async {
      controller.startCountdown(
        duration: const Duration(seconds: 12),
        action: SleepStopAction.pause,
        fadeOutAudio: true,
        disableAutoplayOnTrigger: true,
      );

      expect(controller.isActive, isTrue);
      expect(controller.mode, SleepTimerMode.countdown);
      expect(controller.compactBadgeLabel, '00:12');

      // 12 -> 11: not fading yet
      controller.tickForTest();
      expect(controller.remainingDuration, const Duration(seconds: 11));
      expect(volumeChanges, isEmpty);

      // 11 -> 10: enters fade-out
      controller.tickForTest();
      expect(controller.remainingDuration, const Duration(seconds: 10));
      expect(controller.isEndingSoon, isTrue);
      expect(volumeChanges.last, closeTo(1.0, 0.01));

      // Tick down to 1s remaining
      for (var i = 0; i < 9; i++) {
        controller.tickForTest();
      }
      expect(controller.remainingDuration, const Duration(seconds: 1));
      expect(volumeChanges.last, closeTo(0.1, 0.01));

      // Final tick triggers sleep and restores volume to 1.0
      controller.tickForTest();
      await Future<void>.delayed(Duration.zero);

      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.pause]);
      expect(receivedEvents.length, 1);
      expect(receivedEvents.single.disableAutoplay, isTrue);
      expect(volumeChanges.last, 1.0);
    });

    test('onlyWhilePlaying pauses countdown when video is paused', () {
      controller.startCountdown(
        duration: const Duration(seconds: 30),
        onlyWhilePlaying: true,
      );

      controller.reportPlaybackProgress(
        videoId: 'v1',
        position: const Duration(seconds: 5),
        duration: const Duration(minutes: 5),
        isPlaying: false,
      );
      expect(controller.isPausedWaitingForPlayback, isTrue);

      controller.tickForTest();
      controller.tickForTest();
      expect(controller.remainingDuration, const Duration(seconds: 30));

      controller.reportPlaybackProgress(
        videoId: 'v1',
        position: const Duration(seconds: 6),
        duration: const Duration(minutes: 5),
        isPlaying: true,
      );
      expect(controller.isPausedWaitingForPlayback, isFalse);

      controller.tickForTest();
      expect(controller.remainingDuration, const Duration(seconds: 29));
    });

    test('finishCurrentVideo defers trigger until video completes', () async {
      controller.reportPlaybackProgress(
        videoId: 'v1',
        position: const Duration(seconds: 30),
        duration: const Duration(minutes: 4),
        isPlaying: true,
      );

      controller.startCountdown(
        duration: const Duration(seconds: 2),
        finishCurrentVideo: true,
        action: SleepStopAction.stopAndExitPlayer,
      );

      controller.tickForTest();
      controller.tickForTest();
      await Future<void>.delayed(Duration.zero);

      expect(controller.isActive, isTrue);
      expect(controller.awaitingVideoEnd, isTrue);
      expect(executedActions, isEmpty);

      final stopped = controller.onVideoCompleted(
        videoId: 'v1',
        hasMoreInQueue: true,
      );
      await Future<void>.delayed(Duration.zero);

      expect(stopped, isTrue);
      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.stopAndExitPlayer]);
    });

    test('extend adds duration and restores volume during fade-out', () {
      controller.startCountdown(
        duration: const Duration(seconds: 5),
        fadeOutAudio: true,
      );
      controller.tickForTest();
      expect(controller.isFadingOut, isTrue);

      controller.extend(const Duration(minutes: 5));
      expect(controller.remainingDuration, const Duration(minutes: 5, seconds: 4));
      expect(controller.isFadingOut, isFalse);
      expect(volumeChanges.last, 1.0);
    });
  });

  group('SleepTimerController scheduled clock time flow', () {
    test('schedules today when ahead and rolls over to tomorrow when passed',
        () {
      controller.startScheduledTime(
        timeOfDay: const TimeOfDay(hour: 23, minute: 30),
      );
      expect(controller.targetDateTime, DateTime(2026, 12, 31, 23, 30));

      controller.startScheduledTime(
        timeOfDay: const TimeOfDay(hour: 1, minute: 15),
      );
      expect(controller.targetDateTime, DateTime(2027, 1, 1, 1, 15));
    });

    test('triggers when clock reaches scheduled time', () async {
      controller.startScheduledTime(
        timeOfDay: const TimeOfDay(hour: 22, minute: 1),
        action: SleepStopAction.pauseAndCloseApp,
      );

      fakeNow = DateTime(2026, 12, 31, 22, 1, 0);
      controller.tickForTest();
      await Future<void>.delayed(Duration.zero);

      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.pauseAndCloseApp]);
    });
  });

  group('SleepTimerController video & queue flows', () {
    test('endOfVideo stops on first completion', () async {
      controller.startEndOfVideo();
      expect(controller.compactBadgeLabel, 'End');

      final stopped = controller.onVideoCompleted(
        videoId: 'vid-1',
        hasMoreInQueue: true,
      );
      await Future<void>.delayed(Duration.zero);

      expect(stopped, isTrue);
      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.pause]);
    });

    test('videoCount counts down across multiple video completions', () async {
      controller.startVideoCount(videoCount: 3);
      expect(controller.remainingVideos, 3);
      expect(controller.compactBadgeLabel, '3v');

      expect(
        controller.onVideoCompleted(videoId: 'v1', hasMoreInQueue: true),
        isFalse,
      );
      expect(controller.remainingVideos, 2);

      expect(
        controller.onVideoCompleted(videoId: 'v2', hasMoreInQueue: true),
        isFalse,
      );
      expect(controller.remainingVideos, 1);

      expect(
        controller.onVideoCompleted(videoId: 'v3', hasMoreInQueue: true),
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.pause]);
    });

    test('endOfQueue allows advancing while queue has items and stops at end',
        () async {
      controller.startEndOfQueue();
      expect(controller.compactBadgeLabel, 'Queue');

      expect(
        controller.onVideoCompleted(videoId: 'q1', hasMoreInQueue: true),
        isFalse,
      );
      expect(controller.isActive, isTrue);

      expect(
        controller.onVideoCompleted(videoId: 'q2', hasMoreInQueue: false),
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.pause]);
    });

    test('videoTimestamp triggers at target position and cancels on video change',
        () async {
      controller.startVideoTimestamp(
        videoId: 'vid-A',
        targetTimestamp: const Duration(minutes: 5),
        currentPosition: const Duration(minutes: 4, seconds: 55),
      );

      // 4s remaining triggers fade-out
      controller.reportPlaybackProgress(
        videoId: 'vid-A',
        position: const Duration(minutes: 4, seconds: 56),
        duration: const Duration(minutes: 10),
        isPlaying: true,
      );
      expect(controller.isFadingOut, isTrue);

      // Reaching 5:00 triggers stop
      controller.reportPlaybackProgress(
        videoId: 'vid-A',
        position: const Duration(minutes: 5, seconds: 0),
        duration: const Duration(minutes: 10),
        isPlaying: true,
      );
      await Future<void>.delayed(Duration.zero);

      expect(controller.isActive, isFalse);
      expect(executedActions, [SleepStopAction.pause]);

      // Switching to a different video clears a timestamp timer cleanly
      controller.startVideoTimestamp(
        videoId: 'vid-A',
        targetTimestamp: const Duration(minutes: 5),
      );
      controller.reportPlaybackProgress(
        videoId: 'vid-B',
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 10),
        isPlaying: true,
      );
      expect(controller.isActive, isFalse);
    });
  });
}
