import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/application.dart';
import 'package:fluxtube/core/constants.dart';
import 'package:fluxtube/core/player/playback_queue.dart';
import 'package:fluxtube/core/strings.dart';
import 'package:fluxtube/domain/saved/models/local_store.dart';
import 'package:fluxtube/domain/watch/models/basic_info.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/infrastructure/playlist/local_playlist_service.dart';
import 'package:fluxtube/presentation/routes/app_routes.dart';
import 'package:fluxtube/presentation/settings/utils/launch_url.dart';
import 'package:fluxtube/presentation/watch/widgets/queue_sheet.dart';
import 'package:fluxtube/presentation/watch/widgets/redesigned/share_bottom_sheet.dart';
import 'package:fluxtube/widgets/thumbnail_image.dart';

/// Unified metadata passed into the reusable 3-dot video action menu.
class VideoMenuData {
  const VideoMenuData({
    required this.videoId,
    required this.channelId,
    this.title,
    this.thumbnailUrl,
    this.channelName,
    this.channelThumbnailUrl,
    this.uploaderVerified,
    this.duration,
    this.views,
    this.uploadedDate,
    this.isLive,
  });

  final String videoId;
  final String channelId;
  final String? title;
  final String? thumbnailUrl;
  final String? channelName;
  final String? channelThumbnailUrl;
  final bool? uploaderVerified;
  final int? duration;
  final int? views;
  final String? uploadedDate;
  final bool? isLive;

  VideoBasicInfo toBasicInfo() => VideoBasicInfo(
        id: videoId,
        title: title,
        thumbnailUrl: thumbnailUrl,
        channelName: channelName,
        channelThumbnailUrl: channelThumbnailUrl,
        channelId: channelId,
        uploaderVerified: uploaderVerified,
      );

  /// Helper to cleanly extract a YouTube video id from URLs like
  /// `/watch?v=VIDEO_ID`, `https://www.youtube.com/watch?v=VIDEO_ID&...`,
  /// or `/shorts/VIDEO_ID`.
  static String extractVideoId(String? rawUrlOrId) {
    if (rawUrlOrId == null || rawUrlOrId.isEmpty) return '';
    if (!rawUrlOrId.contains('/') && !rawUrlOrId.contains('?')) {
      return rawUrlOrId;
    }
    final uri = Uri.tryParse(rawUrlOrId);
    final vParam = uri?.queryParameters['v'];
    if (vParam != null && vParam.isNotEmpty) return vParam;
    if (rawUrlOrId.contains('v=')) {
      return rawUrlOrId.split('v=').last.split('&').first;
    }
    final pathOnly = rawUrlOrId.split('?').first;
    final segments =
        pathOnly.split('/').where((segment) => segment.isNotEmpty).toList();
    return segments.isEmpty ? '' : segments.last;
  }

  /// Helper to extract a channel id from uploader URLs like `/channel/UC...`.
  static String extractChannelId(String? rawUrlOrId) {
    if (rawUrlOrId == null || rawUrlOrId.isEmpty) return '';
    final segments =
        rawUrlOrId.split('/').where((segment) => segment.isNotEmpty).toList();
    return segments.isEmpty ? '' : segments.last.split('?').first;
  }
}

/// Compact 3-dot icon button placed alongside video cards to open
/// [showVideoOptionsSheet].
class VideoOptionsButton extends StatelessWidget {
  const VideoOptionsButton({
    super.key,
    required this.video,
    this.hideGoToChannel = false,
    this.onRemove,
    this.removeLabel,
    this.iconColor,
    this.backgroundColor,
    this.iconSize = 20,
    this.padding = const EdgeInsets.all(6),
  });

  final VideoMenuData video;
  final bool hideGoToChannel;
  final VoidCallback? onRemove;
  final String? removeLabel;
  final Color? iconColor;
  final Color? backgroundColor;
  final double iconSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (video.videoId.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final button = Material(
      color: backgroundColor ?? Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          showVideoOptionsSheet(
            context,
            video: video,
            hideGoToChannel: hideGoToChannel,
            onRemove: onRemove,
            removeLabel: removeLabel,
          );
        },
        customBorder: const CircleBorder(),
        child: Padding(
          padding: padding,
          child: Icon(
            Icons.more_vert_rounded,
            size: iconSize,
            color: iconColor ?? scheme.onSurfaceVariant,
          ),
        ),
      ),
    );

    return Tooltip(
      message: S.of(context).moreOptions,
      child: button,
    );
  }
}

/// Opens a professional action bottom sheet for a video card:
/// Play next, Add/Remove from queue, Save/Unsave, Save to playlist,
/// Share, Copy link, Go to channel, Open on YouTube, and optional remove action.
void showVideoOptionsSheet(
  BuildContext context, {
  required VideoMenuData video,
  bool hideGoToChannel = false,
  VoidCallback? onRemove,
  String? removeLabel,
}) {
  if (video.videoId.isEmpty) return;

  final basicInfo = video.toBasicInfo();
  final screenContext = context;

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final theme = Theme.of(sheetCtx);
      final scheme = theme.colorScheme;
      final locals = S.of(sheetCtx);
      final queue = PlaybackQueue();
      final isInUserQueue =
          queue.isUserManaged && queue.contains(video.videoId);

      final savedBloc = BlocProvider.of<SavedBloc>(screenContext);
      final settingsBloc = BlocProvider.of<SettingsBloc>(screenContext);
      final currentProfile = settingsBloc.state.currentProfile;
      final existingSaved = savedBloc.state.localSavedVideos
          .where((v) => v.id == video.videoId)
          .firstOrNull;
      final existingHistory = savedBloc.state.localSavedHistoryVideos
          .where((v) => v.id == video.videoId)
          .firstOrNull;
      final isSaved = existingSaved != null;

      return Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.82,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _sheetHandle(sheetCtx),
                  // Compact video preview header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 72,
                            height: 41,
                            child: video.thumbnailUrl != null &&
                                    video.thumbnailUrl!.isNotEmpty
                                ? ThumbnailImage.small(
                                    url: video.thumbnailUrl!,
                                    width: 72,
                                    height: 41,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => ColoredBox(
                                      color: scheme.surfaceContainerHigh,
                                      child: Icon(
                                        Icons.play_circle_outline,
                                        size: 20,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  )
                                : ColoredBox(
                                    color: scheme.surfaceContainerHigh,
                                    child: Icon(
                                      Icons.play_circle_outline,
                                      size: 20,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                video.title ?? locals.noVideoTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  height: 1.25,
                                ),
                              ),
                              if (video.channelName != null &&
                                  video.channelName!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  video.channelName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 4),

                  // 1. Play next
                  _ActionTile(
                    icon: Icons.playlist_play_rounded,
                    label: locals.playNext,
                    onTap: () {
                      queue.addNext(basicInfo);
                      Navigator.pop(sheetCtx);
                      _showQueueToast(
                        screenContext,
                        locals.addedToPlayNext,
                        locals.viewQueue,
                      );
                    },
                  ),

                  // 2. Add to queue / Remove from queue
                  _ActionTile(
                    icon: isInUserQueue
                        ? Icons.remove_from_queue_rounded
                        : Icons.queue_music_rounded,
                    label: isInUserQueue
                        ? locals.removeFromQueue
                        : locals.addToQueue,
                    accent: !isInUserQueue,
                    onTap: () {
                      if (isInUserQueue) {
                        queue.removeById(video.videoId);
                        Navigator.pop(sheetCtx);
                        _showToast(screenContext, locals.removeFromQueue);
                      } else {
                        final added = queue.add(basicInfo);
                        Navigator.pop(sheetCtx);
                        _showQueueToast(
                          screenContext,
                          added ? locals.addedToQueue : locals.alreadyInQueue,
                          locals.viewQueue,
                        );
                      }
                    },
                  ),

                  // 3. Save / Remove from saved (library)
                  if (onRemove == null)
                    _ActionTile(
                      icon: isSaved
                          ? CupertinoIcons.bookmark_fill
                          : CupertinoIcons.bookmark,
                      label:
                          isSaved ? locals.removeFromSaved : locals.saveVideo,
                      onTap: () {
                        final nextSaved = !isSaved;
                        savedBloc.add(
                          SavedEvent.addVideoInfo(
                            videoInfo: LocalStoreVideoInfo(
                              id: video.videoId,
                              title: video.title,
                              views: video.views ?? existingHistory?.views,
                              thumbnail: video.thumbnailUrl,
                              uploadedDate: video.uploadedDate ??
                                  existingHistory?.uploadedDate,
                              uploaderAvatar: video.channelThumbnailUrl ??
                                  existingHistory?.uploaderAvatar,
                              uploaderName: video.channelName,
                              uploaderId: video.channelId,
                              duration:
                                  video.duration ?? existingHistory?.duration,
                              uploaderVerified: video.uploaderVerified,
                              isSaved: nextSaved,
                              isHistory: existingHistory?.isHistory ?? false,
                              isLive: video.isLive ?? existingHistory?.isLive,
                              playbackPosition:
                                  existingHistory?.playbackPosition,
                              time: DateTime.now(),
                              profileName: currentProfile,
                            ),
                            profileName: currentProfile,
                          ),
                        );
                        Navigator.pop(sheetCtx);
                        _showToast(
                          screenContext,
                          nextSaved
                              ? locals.savedToLibrary
                              : locals.removedFromSaved,
                        );
                      },
                    ),

                  // 4. Save to local playlist
                  _ActionTile(
                    icon: Icons.playlist_add_rounded,
                    label: locals.saveToPlaylist,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      showVideoPlaylistPicker(screenContext, basicInfo);
                    },
                  ),

                  // 5. Share
                  _ActionTile(
                    icon: CupertinoIcons.share,
                    label: locals.share,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      ShareBottomSheet.show(
                        screenContext,
                        videoId: video.videoId,
                        videoTitle: video.title ?? '',
                        thumbnailUrl: video.thumbnailUrl,
                      );
                    },
                  ),

                  // 6. Copy link
                  _ActionTile(
                    icon: Icons.link_rounded,
                    label: locals.copyLink,
                    onTap: () {
                      Clipboard.setData(
                        ClipboardData(text: '$kYTBaseUrl${video.videoId}'),
                      );
                      Navigator.pop(sheetCtx);
                      _showToast(screenContext, locals.copiedToClipboard);
                    },
                  ),

                  // 7. Go to channel
                  if (!hideGoToChannel && video.channelId.isNotEmpty)
                    _ActionTile(
                      icon: Icons.account_circle_outlined,
                      label: locals.goToChannel,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        router.pushNamed(
                          'channel',
                          pathParameters: {'channelId': video.channelId},
                          queryParameters: {
                            if (video.channelThumbnailUrl != null)
                              'avatarUrl': video.channelThumbnailUrl!,
                          },
                        );
                      },
                    ),

                  // 8. Open on YouTube
                  _ActionTile(
                    icon: Icons.open_in_new_rounded,
                    label: locals.openOnYouTube,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      urlLaunchWithSettings(
                        screenContext,
                        '$kYTBaseUrl${video.videoId}',
                      );
                    },
                  ),

                  // Optional destructive action (e.g. remove from saved/history)
                  if (onRemove != null) ...[
                    Divider(
                      height: 8,
                      color: scheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                    _ActionTile(
                      icon: CupertinoIcons.delete,
                      label: removeLabel ?? locals.delete,
                      isDestructive: true,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        onRemove();
                      },
                    ),
                  ],

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Reusable local playlist picker sheet with "+ New" creation flow.
void showVideoPlaylistPicker(BuildContext context, VideoBasicInfo basicInfo) {
  final service = LocalPlaylistService();
  service.load();

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ListenableBuilder(
      listenable: service,
      builder: (builderContext, _) {
        final colors = Theme.of(builderContext).colorScheme;
        final locals = S.of(builderContext);
        final playlists = service.playlists;
        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _sheetHandle(builderContext),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Text(
                        locals.saveToPlaylist,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _createAndAddPlaylist(context, basicInfo, service);
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          locals.newPlaylistShort,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: colors.outlineVariant.withValues(alpha: 0.35),
                ),
                if (playlists.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      locals.noPlaylistsYetPicker,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ...playlists.map(
                  (p) => ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: const Icon(Icons.playlist_play_rounded, size: 22),
                    title: Text(p.name, style: const TextStyle(fontSize: 14)),
                    subtitle: Text(
                      locals.videoCountLabel(p.videoIds.length),
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    trailing: service.hasVideo(p.id, basicInfo.id)
                        ? Icon(Icons.check_rounded,
                            color: colors.primary, size: 20)
                        : null,
                    onTap: () {
                      service.addVideo(
                        p.id,
                        basicInfo.id,
                        basicInfo.title ?? '',
                        thumbnailUrl: basicInfo.thumbnailUrl,
                        channelName: basicInfo.channelName,
                        channelId: basicInfo.channelId,
                      );
                      Navigator.pop(ctx);
                      _showToast(context, locals.addedToPlaylist(p.name));
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    ),
  );
}

void _createAndAddPlaylist(
  BuildContext context,
  VideoBasicInfo basicInfo,
  LocalPlaylistService service,
) {
  final controller = TextEditingController();
  final locals = S.of(context);
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(locals.newPlaylist),
      content: TextField(
        autofocus: true,
        controller: controller,
        decoration: InputDecoration(hintText: locals.playlistNameHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(locals.cancel),
        ),
        TextButton(
          onPressed: () {
            final name = controller.text.trim();
            Navigator.pop(dialogContext);
            if (name.isEmpty) return;
            final playlist = service.create(name);
            service.addVideo(
              playlist.id,
              basicInfo.id,
              basicInfo.title ?? '',
              thumbnailUrl: basicInfo.thumbnailUrl,
              channelName: basicInfo.channelName,
              channelId: basicInfo.channelId,
            );
            _showToast(context, locals.addedToPlaylist(name));
          },
          child: Text(locals.createAction),
        ),
      ],
    ),
  ).then((_) => controller.dispose());
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isDestructive
        ? scheme.error
        : accent
            ? scheme.primary
            : scheme.onSurface;

    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(icon, size: 22, color: color),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
          color: color,
        ),
      ),
      onTap: onTap,
    );
  }
}

Widget _sheetHandle(BuildContext context) {
  return Container(
    margin: const EdgeInsets.only(top: 10),
    width: 40,
    height: 4,
    decoration: BoxDecoration(
      color:
          Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
      borderRadius: AppRadius.borderFull,
    ),
  );
}

void _showToast(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
}

void _showQueueToast(
  BuildContext context,
  String message,
  String actionLabel,
) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        action: SnackBarAction(
          label: actionLabel,
          onPressed: () {
            if (context.mounted) {
              QueueSheet.show(context);
            }
          },
        ),
      ),
    );
}
