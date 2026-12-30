import 'package:flutter_test/flutter_test.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/domain/watch/models/basic_info.dart';
import 'package:fluxtube/widgets/video_options_sheet.dart';

VideoBasicInfo _v(String id) => VideoBasicInfo(
      id: id,
      title: 'Title $id',
      channelName: 'Channel $id',
      channelId: 'ch_$id',
    );

void main() {
  late PlaybackQueue queue;

  setUp(() {
    queue = PlaybackQueue();
    queue.activeVideoIdResolver = () => null;
    queue.clear();
  });

  tearDown(() {
    queue.activeVideoIdResolver = null;
    queue.clear();
  });

  group('PlaybackQueue user queue & seeding', () {
    test('drops unrequested auto-seeded items when user adds first video', () {
      // Seed related items while watching v0
      queue.seedFromRelated(current: _v('v0'), related: [_v('r1'), _v('r2')]);
      expect(queue.isUserManaged, isFalse);
      expect(queue.queue.map((e) => e.id), ['v0', 'r1', 'r2']);

      // User is actively watching v0 and queues q1
      queue.activeVideoIdResolver = () => 'v0';
      final added = queue.add(_v('q1'));
      expect(added, isTrue);
      expect(queue.isUserManaged, isTrue);
      expect(queue.queue.map((e) => e.id), ['v0', 'q1']);
      expect(queue.currentIndex, 0);
      expect(queue.nextAfter('v0')?.id, 'q1');
      expect(queue.nextAfter('q1'), isNull);
    });

    test('starts fresh queue when nothing is playing', () {
      queue.seedFromRelated(current: _v('old'), related: [_v('r1')]);
      queue.activeVideoIdResolver = () => null;

      expect(queue.add(_v('a')), isTrue);
      expect(queue.add(_v('b')), isTrue);
      expect(queue.add(_v('a')), isFalse); // no duplicate
      expect(queue.queue.map((e) => e.id), ['a', 'b']);
      expect(queue.currentIndex, 0);
    });

    test('addNext inserts immediately after current and moves existing item',
        () {
      queue.add(_v('a'));
      queue.add(_v('b'));
      queue.add(_v('c'));
      queue.moveTo(0); // current = a

      queue.addNext(_v('d'));
      expect(queue.queue.map((e) => e.id), ['a', 'd', 'b', 'c']);

      // Moving existing 'c' to play next
      queue.addNext(_v('c'));
      expect(queue.queue.map((e) => e.id), ['a', 'c', 'd', 'b']);
      expect(queue.current?.id, 'a');
    });

    test('seedFromRelated does not overwrite user-managed queue', () {
      queue.add(_v('a'));
      queue.add(_v('b'));
      queue.seedFromRelated(current: _v('b'), related: [_v('r1'), _v('r2')]);
      expect(queue.queue.map((e) => e.id), ['a', 'b']);
      expect(queue.currentIndex, 1);
    });
  });

  group('PlaybackQueue.reorder (drag-and-drop)', () {
    test('reorders upcoming items without moving currentIndex', () {
      queue.setQueue([_v('a'), _v('b'), _v('c'), _v('d')], startIndex: 0);
      // Drag 'd' (3) to index 1
      queue.reorder(3, 1);
      expect(queue.queue.map((e) => e.id), ['a', 'd', 'b', 'c']);
      expect(queue.currentIndex, 0);
      expect(queue.nextAfter('a')?.id, 'd');
    });

    test('dragging current item down keeps cursor anchored on current item',
        () {
      queue.setQueue([_v('a'), _v('b'), _v('c'), _v('d')], startIndex: 1);
      // ReorderableListView passes newIndex=4 when moving index 1 to end
      queue.reorder(1, 4);
      expect(queue.queue.map((e) => e.id), ['a', 'c', 'd', 'b']);
      expect(queue.currentIndex, 3);
      expect(queue.current?.id, 'b');
    });

    test('dragging item before current to after current decrements cursor', () {
      queue.setQueue([_v('a'), _v('b'), _v('c'), _v('d')], startIndex: 2);
      // Drag 'a' (0) down past 'c' (newIndex = 3 -> target 2)
      queue.reorder(0, 3);
      expect(queue.queue.map((e) => e.id), ['b', 'c', 'a', 'd']);
      expect(queue.currentIndex, 1);
      expect(queue.current?.id, 'c');
    });

    test('dragging item after current to before current increments cursor', () {
      queue.setQueue([_v('a'), _v('b'), _v('c'), _v('d')], startIndex: 1);
      // Drag 'd' (3) up to index 0
      queue.reorder(3, 0);
      expect(queue.queue.map((e) => e.id), ['d', 'a', 'b', 'c']);
      expect(queue.currentIndex, 2);
      expect(queue.current?.id, 'b');
    });

    test('reordering an auto-seeded queue promotes it to user-managed', () {
      queue.seedFromRelated(current: _v('a'), related: [_v('b'), _v('c')]);
      expect(queue.isUserManaged, isFalse);

      queue.reorder(2, 1);
      expect(queue.isUserManaged, isTrue);
      expect(queue.queue.map((e) => e.id), ['a', 'c', 'b']);
    });

    test('reorderItem uses post-removal target indices directly', () {
      queue.setQueue([_v('a'), _v('b'), _v('c'), _v('d')], startIndex: 1);
      // Move 'b' (1) directly to final index 3 (end)
      queue.reorderItem(1, 3);
      expect(queue.queue.map((e) => e.id), ['a', 'c', 'd', 'b']);
      expect(queue.currentIndex, 3);
      expect(queue.current?.id, 'b');

      // Move 'd' (2) directly to final index 0 (start)
      queue.reorderItem(2, 0);
      expect(queue.queue.map((e) => e.id), ['d', 'a', 'c', 'b']);
      expect(queue.currentIndex, 3);
      expect(queue.current?.id, 'b');
    });
  });

  group('VideoMenuData URL extractors', () {
    test('extractVideoId handles full URLs, relative URLs, and raw IDs', () {
      expect(VideoMenuData.extractVideoId('dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(VideoMenuData.extractVideoId('/watch?v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(
        VideoMenuData.extractVideoId(
            'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=42s'),
        'dQw4w9WgXcQ',
      );
      expect(
        VideoMenuData.extractVideoId('https://youtu.be/dQw4w9WgXcQ?si=abc'),
        'dQw4w9WgXcQ',
      );
    });

    test('extractChannelId handles channel URLs and handles', () {
      expect(
        VideoMenuData.extractChannelId('https://www.youtube.com/channel/UC123'),
        'UC123',
      );
      expect(VideoMenuData.extractChannelId('/channel/UC456'), 'UC456');
      expect(VideoMenuData.extractChannelId('UC789'), 'UC789');
    });
  });
}
