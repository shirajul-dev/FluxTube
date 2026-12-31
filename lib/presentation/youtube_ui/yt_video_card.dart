import 'package:flutter/material.dart';
import 'package:fluxtube/core/operations/math_operations.dart';
import 'package:fluxtube/core/youtube_theme.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/widgets/thumbnail_image.dart';
import 'package:fluxtube/widgets/video_options_sheet.dart';
import 'package:go_router/go_router.dart';

/// 100% Official YouTube Android edge-to-edge feed video card:
///  * Full-bleed 16:9 thumbnail (`borderRadius: 0`) with dark rounded-4
///    duration badge bottom-right (or red LIVE badge)
///  * Optional red bottom watch-progress bar
///  * Below thumbnail: 36dp circular channel avatar + 2-line video title +
///    single muted metadata line (`Channel • 125K views • 2 days ago`) +
///    right-aligned 3-dot action menu button.
class YtVideoCard extends StatelessWidget {
  const YtVideoCard({
    super.key,
    required this.title,
    this.thumbnailUrl,
    this.channelName,
    this.channelAvatarUrl,
    this.channelId,
    this.views,
    this.uploadedDate,
    this.durationSeconds,
    this.isLive = false,
    this.watchedFraction,
    this.menuData,
    this.onTap,
    this.hideChannelAvatar = false,
    this.availabilityBadge,
  });

  final String title;
  final String? thumbnailUrl;
  final String? channelName;
  final String? channelAvatarUrl;
  final String? channelId;
  final int? views;
  final String? uploadedDate;
  final int? durationSeconds;
  final bool isLive;
  final double? watchedFraction;
  final VideoMenuData? menuData;
  final VoidCallback? onTap;
  final bool hideChannelAvatar;
  final Widget? availabilityBadge;

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    final textPrimary = YtColors.textPrimary(context);
    final textSecondary = YtColors.textSecondary(context);
    final placeholderColor = YtColors.chipBg(context);

    final durationText = isLive
        ? locals.live.toUpperCase()
        : formatDuration(durationSeconds);
    final showDuration = isLive ||
        (durationSeconds != null &&
            durationSeconds! > 0 &&
            durationText.isNotEmpty);

    final metaParts = <String>[];
    if (!hideChannelAvatar &&
        channelName != null &&
        channelName!.trim().isNotEmpty) {
      metaParts.add(channelName!.trim());
    }
    if (views != null && views! >= 0) {
      metaParts.add('${formatCount(views.toString())} ${locals.videoViews(views!)}');
    }
    if (uploadedDate != null &&
        uploadedDate!.trim().isNotEmpty &&
        uploadedDate != locals.noUploadDate) {
      metaParts.add(uploadedDate!.trim());
    }

    return InkWell(
      onTap: onTap,
      onLongPress: menuData == null
          ? null
          : () => showVideoOptionsSheet(
                context,
                video: menuData!,
                hideGoToChannel: hideChannelAvatar,
              ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Full-bleed edge-to-edge 16:9 thumbnail
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
                  ThumbnailImage(url: thumbnailUrl!, fit: BoxFit.cover)
                else
                  ColoredBox(color: placeholderColor),
                if (availabilityBadge != null)
                  Positioned(top: 8, left: 8, child: availabilityBadge!),
                if (showDuration)
                  Positioned(
                    right: 8,
                    bottom: watchedFraction != null ? 10 : 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isLive
                            ? YtColors.liveRed
                            : Colors.black.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLive) ...[
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                          Text(
                            durationText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (watchedFraction != null && watchedFraction! > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                      value: watchedFraction!.clamp(0.0, 1.0),
                      minHeight: 3,
                      color: YtColors.red,
                      backgroundColor: Colors.white24,
                    ),
                  ),
              ],
            ),
          ),

          // Metadata row
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!hideChannelAvatar) ...[
                  GestureDetector(
                    onTap: (channelId != null && channelId!.isNotEmpty)
                        ? () => context.goNamed(
                              'channel',
                              pathParameters: {'channelId': channelId!},
                              queryParameters: {
                                if (channelAvatarUrl != null)
                                  'avatarUrl': channelAvatarUrl!,
                              },
                            )
                        : null,
                    child: _YtChannelAvatar(
                      url: channelAvatarUrl,
                      name: channelName,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          height: 1.28,
                        ),
                      ),
                      if (metaParts.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          metaParts.join(' • '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (menuData != null)
                  VideoOptionsButton(
                    video: menuData!,
                    hideGoToChannel: hideChannelAvatar,
                    iconColor: textPrimary,
                    iconSize: 20,
                    padding: const EdgeInsets.all(6),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _YtChannelAvatar extends StatelessWidget {
  const _YtChannelAvatar({this.url, this.name});

  final String? url;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final bg = YtColors.chipBg(context);
    final fg = YtColors.textPrimary(context);
    if (url != null && url!.isNotEmpty) {
      return CircleAvatar(
        radius: 18,
        backgroundColor: bg,
        backgroundImage: cachedAvatarProvider(url!, logicalDiameter: 36),
      );
    }
    final initial = (name ?? '').trim().isNotEmpty
        ? name!.trim().substring(0, 1).toUpperCase()
        : '?';
    return CircleAvatar(
      radius: 18,
      backgroundColor: bg,
      child: Text(
        initial,
        style: TextStyle(
          color: fg,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
