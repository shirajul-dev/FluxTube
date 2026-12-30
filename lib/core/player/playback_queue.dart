import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/domain/watch/models/basic_info.dart';

/// The single playback queue for the app.
///
/// It serves two roles:
///
///  * a **user queue** — videos the viewer explicitly added via "Play next" /
///    "Add to queue" or arranged via drag-and-drop. Once one exists it owns
///    playback order and is never overwritten by related-stream seeding.
///  * an **autoplay fallback** — seeded from the current video's related
///    streams by the watch screens, so "play next" still works when the viewer
///    has not queued anything. It wraps around at the end; a user queue does
///    not.
class PlaybackQueue extends ChangeNotifier {
  static final PlaybackQueue _instance = PlaybackQueue._();
  factory PlaybackQueue() => _instance;
  PlaybackQueue._();

  final List<VideoBasicInfo> _queue = [];
  int _currentIndex = -1;
  bool _userManaged = false;

  /// Optional test override to supply the currently playing video ID without
  /// touching platform channels.
  @visibleForTesting
  String? Function()? activeVideoIdResolver;

  List<VideoBasicInfo> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  bool get isEmpty => _queue.isEmpty;
  bool get hasNext => _currentIndex < _queue.length - 1;
  bool get hasPrevious => _currentIndex > 0;

  /// Whether the viewer has hand-built this queue. Autoplay seeding is a no-op
  /// while this is true, and the queue does not wrap at the end.
  bool get isUserManaged => _userManaged;

  VideoBasicInfo? get current =>
      _currentIndex >= 0 && _currentIndex < _queue.length
          ? _queue[_currentIndex]
          : null;

  VideoBasicInfo? get next => hasNext ? _queue[_currentIndex + 1] : null;

  bool contains(String videoId) =>
      videoId.isNotEmpty && _queue.any((v) => v.id == videoId);

  String? _resolveActiveVideoId() {
    if (activeVideoIdResolver != null) return activeVideoIdResolver!();
    try {
      final controller = GlobalPlayerController();
      return controller.hasNativeExoPlayer ? controller.currentVideoId : null;
    } catch (_) {
      return null;
    }
  }

  /// Promotes an auto-seeded fallback queue into a clean user-managed queue.
  ///
  /// If a video is actively playing and sits at [current], keep only that
  /// currently playing entry as slot 0 (dropping unrequested auto-seeded
  /// related videos behind it). Otherwise clear the stale fallback list.
  void _promoteToUserQueue() {
    if (_userManaged) return;
    final activeId = _resolveActiveVideoId();
    VideoBasicInfo? playing;
    if (activeId != null && activeId.isNotEmpty) {
      final idx = _queue.indexWhere((v) => v.id == activeId);
      if (idx >= 0) {
        playing = _queue[idx];
      }
    }
    _queue.clear();
    if (playing != null) {
      _queue.add(playing);
      _currentIndex = 0;
    } else {
      _currentIndex = -1;
    }
    _userManaged = true;
  }

  /// Appends [video] to the end of the user queue.
  ///
  /// Returns `true` if added, or `false` if a video with the same ID was
  /// already present in the user queue (or [video.id] is empty).
  bool add(VideoBasicInfo video) {
    if (video.id.isEmpty) return false;
    _promoteToUserQueue();
    if (_queue.any((v) => v.id == video.id)) {
      log('[Queue] Already in queue: ${video.title}');
      return false;
    }
    _queue.add(video);
    if (_currentIndex < 0) _currentIndex = 0;
    notifyListeners();
    log('[Queue] Added: ${video.title}, size=${_queue.length}');
    return true;
  }

  /// Inserts [video] directly after the currently playing item so it plays next.
  ///
  /// If [video] already exists elsewhere in the user queue, it is moved to the
  /// next-up slot rather than duplicated.
  void addNext(VideoBasicInfo video) {
    if (video.id.isEmpty) return;
    _promoteToUserQueue();

    if (_queue.isEmpty || _currentIndex < 0) {
      _queue.add(video);
      _currentIndex = 0;
      notifyListeners();
      log('[Queue] Added next (as first): ${video.title}');
      return;
    }

    final existingIndex = _queue.indexWhere((v) => v.id == video.id);
    if (existingIndex == _currentIndex) {
      // Already the currently playing item.
      notifyListeners();
      return;
    }
    if (existingIndex >= 0) {
      _queue.removeAt(existingIndex);
      if (existingIndex < _currentIndex) {
        _currentIndex--;
      }
    }

    final insertIndex = (_currentIndex + 1).clamp(0, _queue.length);
    _queue.insert(insertIndex, video);
    notifyListeners();
    log('[Queue] Added next at $insertIndex: ${video.title}');
  }

  void remove(VideoBasicInfo video) {
    removeAt(_queue.indexOf(video));
  }

  void removeById(String videoId) {
    final index = _queue.indexWhere((v) => v.id == videoId);
    if (index >= 0) removeAt(index);
  }

  void removeAt(int index) {
    if (index < 0 || index >= _queue.length) return;
    final video = _queue.removeAt(index);
    // Only entries *before* the cursor shift it. Removing the current entry
    // leaves the cursor on the slot the next video just moved into.
    if (index < _currentIndex) {
      _currentIndex--;
    }
    if (_queue.isEmpty) {
      _currentIndex = -1;
      _userManaged = false;
    } else if (_currentIndex >= _queue.length) {
      _currentIndex = _queue.length - 1;
    }
    notifyListeners();
    log('[Queue] Removed at $index: ${video.title}');
  }

  /// Reorders the item at [oldIndex] to [newIndex] (following Flutter's
  /// legacy `onReorder` semantics where moving downward passes [newIndex]
  /// prior to removing [oldIndex]).
  void reorder(int oldIndex, int newIndex) {
    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    reorderItem(oldIndex, targetIndex);
  }

  /// Reorders the item at [oldIndex] to final index [newIndex] (matching
  /// Flutter's `ReorderableListView.onReorderItem` callback where [newIndex]
  /// is already adjusted for the removed item).
  ///
  /// Keeps [_currentIndex] anchored to the same currently playing video and
  /// marks the queue as user-managed so custom ordering is preserved.
  void reorderItem(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    final targetIndex = newIndex.clamp(0, _queue.length - 1);
    if (oldIndex == targetIndex) return;

    final moved = _queue.removeAt(oldIndex);
    _queue.insert(targetIndex, moved);

    if (_currentIndex == oldIndex) {
      _currentIndex = targetIndex;
    } else if (oldIndex < _currentIndex && targetIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && targetIndex <= _currentIndex) {
      _currentIndex += 1;
    }

    _userManaged = true;
    notifyListeners();
    log('[Queue] Reordered $oldIndex -> $targetIndex (current=$_currentIndex)');
  }

  void moveTo(int index) {
    if (index < 0 || index >= _queue.length) return;
    _currentIndex = index;
    notifyListeners();
    log('[Queue] Moved to index: $index');
  }

  void playNext() {
    if (hasNext) {
      _currentIndex++;
      notifyListeners();
      log('[Queue] Playing next, index=$_currentIndex');
    }
  }

  void setQueue(List<VideoBasicInfo> videos, {int startIndex = 0}) {
    final unique = <String, VideoBasicInfo>{};
    int mappedStart = 0;
    for (var i = 0; i < videos.length; i++) {
      final video = videos[i];
      if (video.id.isEmpty) continue;
      if (!unique.containsKey(video.id)) {
        if (i == startIndex) mappedStart = unique.length;
        unique[video.id] = video;
      }
    }
    _queue
      ..clear()
      ..addAll(unique.values);
    _currentIndex =
        _queue.isEmpty ? -1 : mappedStart.clamp(0, _queue.length - 1);
    _userManaged = _queue.isNotEmpty;
    notifyListeners();
    log('[Queue] Set queue: ${_queue.length} videos, current=$_currentIndex');
  }

  void clear() {
    _queue.clear();
    _currentIndex = -1;
    _userManaged = false;
    notifyListeners();
    log('[Queue] Cleared');
  }

  void shuffle() {
    if (_queue.length <= 2) return;
    // Keep whatever is playing where it is; shuffle everything after it.
    final pivot = _currentIndex < 0 ? 0 : _currentIndex + 1;
    if (_queue.length - pivot <= 1) return;
    final tail = _queue.sublist(pivot)..shuffle();
    _queue.replaceRange(pivot, _queue.length, tail);
    _userManaged = true;
    notifyListeners();
    log('[Queue] Shuffled ${tail.length} upcoming videos');
  }

  /// Seeds the autoplay fallback from [current]'s related streams.
  ///
  /// Does nothing to the ordering of a user-built queue — it only moves the
  /// cursor onto [current] if that video is already queued.
  void seedFromRelated({
    required VideoBasicInfo current,
    required Iterable<VideoBasicInfo> related,
  }) {
    if (current.id.isEmpty) return;

    if (_userManaged) {
      final index = _queue.indexWhere((video) => video.id == current.id);
      if (index >= 0 && index != _currentIndex) {
        _currentIndex = index;
        notifyListeners();
      }
      return;
    }

    final unique = <String, VideoBasicInfo>{current.id: current};
    for (final video in related) {
      if (video.id.isEmpty) continue;
      unique.putIfAbsent(video.id, () => video);
    }
    _queue
      ..clear()
      ..addAll(unique.values);
    _currentIndex = 0;
    notifyListeners();
    log('[Queue] Seeded ${_queue.length - 1} related videos');
  }

  /// The video to play after [currentVideoId].
  ///
  /// An autoplay-seeded queue wraps around so playback never dead-ends; a
  /// user-built queue stops at its last entry.
  VideoBasicInfo? nextAfter(String? currentVideoId) {
    if (_queue.isEmpty) return null;
    if (currentVideoId == null) return _queue.first;

    final index = _queue.indexWhere((video) => video.id == currentVideoId);

    if (index == -1) {
      // Playing something outside the queue. A user queue is a list of things
      // they asked for next, so hand back its pending head; an autoplay queue
      // just restarts.
      if (!_userManaged) return _queue.first;
      return current ?? _queue.first;
    }

    if (index == _queue.length - 1) {
      // A user queue ends when it runs out; autoplay wraps so it never
      // dead-ends.
      return _userManaged ? null : _queue.first;
    }

    return _queue[index + 1];
  }

  /// Moves the cursor onto [videoId] when it is already queued. Used when
  /// playback advances by navigation rather than through the sheet.
  void syncCurrent(String videoId) {
    final index = _queue.indexWhere((video) => video.id == videoId);
    if (index >= 0 && index != _currentIndex) {
      _currentIndex = index;
      notifyListeners();
    }
  }
}
