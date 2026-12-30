import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/settings/settings_bloc.dart';
import 'package:fluxtube/application/watch/watch_bloc.dart';
import 'package:fluxtube/core/constants.dart';
import 'package:fluxtube/core/player/global_player_controller.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/domain/watch/models/basic_info.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/presentation/routes/app_routes.dart';
import 'package:fluxtube/widgets/thumbnail_image.dart';

class QueueSheet extends StatelessWidget {
  const QueueSheet({super.key, this.onVideoSelected});

  /// Overrides the default behaviour of navigating to the tapped video.
  final Function(VideoBasicInfo)? onVideoSelected;

  static Future<void> show(
    BuildContext context, {
    Function(VideoBasicInfo)? onVideoSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => QueueSheet(onVideoSelected: onVideoSelected),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return ListenableBuilder(
      listenable: PlaybackQueue(),
      builder: (context, _) {
        final playbackQueue = PlaybackQueue();
        final queue = playbackQueue.queue;
        final current = playbackQueue.currentIndex;
        final activeVideoId = GlobalPlayerController().currentVideoId;
        final hasActivePlayer = GlobalPlayerController().hasNativeExoPlayer;
        final locals = S.of(context);

        return Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHandle(scheme),
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.queue_music_rounded,
                          size: 18,
                          color: scheme.primary,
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
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest,
                                    borderRadius: AppRadius.borderFull,
                                  ),
                                  child: Text(
                                    '${queue.length}',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (queue.length > 1)
                              Text(
                                locals.dragToReorder,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (queue.isNotEmpty && !hasActivePlayer)
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final startIndex =
                                current >= 0 && current < queue.length
                                    ? current
                                    : 0;
                            _play(context, queue[startIndex], startIndex);
                          },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 16),
                          label: Text(
                            locals.playQueue,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (queue.length > 2)
                        IconButton(
                          tooltip: locals.queueShuffle,
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            playbackQueue.shuffle();
                          },
                          icon: Icon(
                            CupertinoIcons.shuffle,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (queue.isNotEmpty)
                        TextButton(
                          onPressed: playbackQueue.clear,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            locals.queueClear,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Compact Autoplay control bar inside Queue Sheet
                BlocSelector<SettingsBloc, SettingsState, bool>(
                  selector: (state) => state.isAutoplayEnabled,
                  builder: (context, isAutoplayEnabled) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: AppRadius.borderMd,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isAutoplayEnabled
                                  ? CupertinoIcons.play_circle_fill
                                  : CupertinoIcons.pause_circle,
                              size: 18,
                              color: isAutoplayEnabled
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAutoplayEnabled
                                    ? locals.autoplayOn
                                    : locals.autoplayOff,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 28,
                              child: Transform.scale(
                                scale: 0.8,
                                child: Switch.adaptive(
                                  value: isAutoplayEnabled,
                                  onChanged: (_) {
                                    HapticFeedback.selectionClick();
                                    context
                                        .read<SettingsBloc>()
                                        .add(SettingsEvent.toggleAutoplay());
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                Divider(
                  color: scheme.outlineVariant.withValues(alpha: 0.3),
                  height: 1,
                ),

                if (queue.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 40,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.queue_music_rounded,
                          size: 40,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          locals.queueEmpty,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ReorderableListView.builder(
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: queue.length,
                      onReorderStart: (_) => HapticFeedback.mediumImpact(),
                      onReorderItem: (oldIndex, newIndex) {
                        HapticFeedback.selectionClick();
                        playbackQueue.reorderItem(oldIndex, newIndex);
                      },
                      proxyDecorator: (child, index, animation) {
                        return AnimatedBuilder(
                          animation: animation,
                          builder: (context, child) {
                            return Material(
                              elevation: 8,
                              color: scheme.surfaceContainerHighest,
                              borderRadius: AppRadius.borderMd,
                              clipBehavior: Clip.antiAlias,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: AppRadius.borderMd,
                                  border: Border.all(
                                    color: scheme.primary.withValues(alpha: 0.6),
                                    width: 1.2,
                                  ),
                                ),
                                child: child,
                              ),
                            );
                          },
                          child: child,
                        );
                      },
                      itemBuilder: (context, index) {
                        final video = queue[index];
                        final isCurrent = (activeVideoId != null &&
                                video.id == activeVideoId) ||
                            (activeVideoId == null &&
                                hasActivePlayer &&
                                index == current) ||
                            (activeVideoId == null &&
                                !hasActivePlayer &&
                                false);
                        final isCursor = index == current;
                        final isUpNext = !isCurrent &&
                            current >= 0 &&
                            index == current + 1;

                        return _QueueItemTile(
                          key: ValueKey('queue_${video.id}'),
                          index: index,
                          video: video,
                          isCurrent: isCurrent,
                          isHighlighted: isCurrent || (hasActivePlayer && isCursor),
                          isUpNext: isUpNext,
                          onTap: isCurrent
                              ? () => Navigator.of(context).pop()
                              : () => _play(context, video, index),
                          onRemove: () {
                            HapticFeedback.lightImpact();
                            playbackQueue.removeAt(index);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Moves the cursor and actually opens the video.
  void _play(BuildContext context, VideoBasicInfo video, int index) {
    final watchBloc = BlocProvider.of<WatchBloc>(context);

    PlaybackQueue().moveTo(index);
    Navigator.of(context).pop();

    if (onVideoSelected != null) {
      onVideoSelected!(video);
      return;
    }

    watchBloc.add(WatchEvent.setSelectedVideoBasicDetails(details: video));
    router.goNamed('watch', pathParameters: {
      'videoId': video.id,
      'channelId': video.channelId ?? '',
    });
  }

  Widget _buildHandle(ColorScheme scheme) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _QueueItemTile extends StatelessWidget {
  const _QueueItemTile({
    super.key,
    required this.index,
    required this.video,
    required this.isCurrent,
    required this.isHighlighted,
    required this.isUpNext,
    required this.onTap,
    required this.onRemove,
  });

  final int index;
  final VideoBasicInfo video;
  final bool isCurrent;
  final bool isHighlighted;
  final bool isUpNext;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locals = S.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isHighlighted
            ? scheme.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: AppRadius.borderMd,
        border: isHighlighted
            ? Border.all(
                color: scheme.primary.withValues(alpha: 0.35),
                width: 1,
              )
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.borderMd,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
            child: Row(
              children: [
                // Queue position index or playing indicator
                SizedBox(
                  width: 24,
                  child: Center(
                    child: isHighlighted
                        ? Icon(
                            Icons.graphic_eq_rounded,
                            size: 18,
                            color: scheme.primary,
                          )
                        : Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 6),
                // Thumbnail
                _buildThumbnail(scheme),
                const SizedBox(width: 10),
                // Video title, channel name, status tag
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        video.title ?? locals.noVideoTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13.5,
                          height: 1.25,
                          fontWeight:
                              isHighlighted ? FontWeight.w700 : FontWeight.w500,
                          color: isHighlighted
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (isHighlighted || isUpNext) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: isHighlighted
                                    ? scheme.primary
                                    : scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isHighlighted
                                    ? locals.nowPlaying
                                    : locals.upNext,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: isHighlighted
                                      ? scheme.onPrimary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                          Expanded(
                            child: Text(
                              video.channelName ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Remove from queue
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(),
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                  tooltip: locals.removeFromQueue,
                  onPressed: onRemove,
                ),
                // Drag-and-drop handle (instant drag on touch)
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
                    child: Icon(
                      Icons.drag_handle_rounded,
                      size: 22,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail(ColorScheme scheme) {
    final url = video.thumbnailUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 72,
        height: 41,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (url != null && url.isNotEmpty)
              ThumbnailImage.small(
                url: url,
                width: 72,
                height: 41,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => ColoredBox(
                  color: scheme.surfaceContainerHigh,
                  child: Icon(
                    Icons.play_circle_outline,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: Icon(
                  Icons.play_circle_outline,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            if (isHighlighted)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.42),
                child: const Center(
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
