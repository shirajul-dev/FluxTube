import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Colors, Theme;
import 'package:fluxtube/core/config/ui_design_config.dart';
import 'package:fluxtube/core/constants.dart';
import 'package:fluxtube/core/operations/math_operations.dart';
import 'package:fluxtube/domain/channel/models/invidious/latest_video.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_video_card.dart';
import 'package:fluxtube/widgets/video_options_sheet.dart';
import 'package:fluxtube/widgets/widgets.dart';
import 'package:go_router/go_router.dart';

class InvidiousChannelRelatedVideoInfoCardWidget extends StatelessWidget {
  const InvidiousChannelRelatedVideoInfoCardWidget({
    super.key,
    this.latestVideo,
    this.isSubscribed = false,
    this.subscribeRowVisible = true,
    this.onSubscribeTap,
    this.isLive = false,
    required this.channelId,
    this.authorUrl,
  });

  final String channelId;
  final LatestVideo? latestVideo;
  final bool isSubscribed;
  final bool subscribeRowVisible;
  final VoidCallback? onSubscribeTap;
  final bool isLive;
  final String? authorUrl;

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final String duration =
        formatDuration(isLive ? -1 : latestVideo?.lengthSeconds);
    final videoId = latestVideo?.videoId ?? '';
    final menuData = videoId.isEmpty
        ? null
        : VideoMenuData(
            videoId: videoId,
            channelId: channelId,
            title: latestVideo?.title,
            thumbnailUrl: latestVideo?.videoThumbnails?.isNotEmpty == true
                ? latestVideo!.videoThumbnails!.last.url
                : null,
            channelName: latestVideo?.author,
            channelThumbnailUrl: authorUrl,
            uploaderVerified: latestVideo?.authorVerified,
            duration: latestVideo?.lengthSeconds,
            views: latestVideo?.viewCount,
            uploadedDate: latestVideo?.published?.toString(),
            isLive: isLive,
          );
    if (UiDesignScope.isYouTube(context)) {
      return YtVideoCard(
        title: latestVideo?.title ?? locals.noVideoTitle,
        thumbnailUrl: latestVideo?.videoThumbnails?.isNotEmpty == true
            ? latestVideo!.videoThumbnails!.last.url
            : null,
        channelName: latestVideo?.author,
        channelAvatarUrl: authorUrl,
        channelId: channelId,
        views: latestVideo?.viewCount,
        uploadedDate: latestVideo?.published?.toString(),
        durationSeconds: latestVideo?.lengthSeconds,
        isLive: isLive,
        menuData: menuData,
        hideChannelAvatar: !subscribeRowVisible,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 5, left: 20, right: 20, bottom: 10),
      child: Column(
        children: [
          Container(
              margin: const EdgeInsets.only(bottom: 10),
              width: double.infinity,
              height: 230,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(20),
                image: latestVideo?.videoThumbnails?.last.url != null
                    ? DecorationImage(
                        image: cachedThumbnailProvider(latestVideo!.videoThumbnails!.last.url!),
                        fit: BoxFit.cover)
                    : null,
              ),
              child: Align(
                  alignment: const Alignment(0.85, 0.85),
                  child: Container(
                      color: duration == "Live" ? scheme.error : Colors.black87,
                      padding: const EdgeInsets.only(right: 5, left: 5),
                      child: Text(
                        duration,
                        style: const TextStyle(color: Colors.white),
                      )))),
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 12),
            child: Column(
              children: [
                // * caption row + 3-dot action menu
                CaptionRowWidget(
                  caption: latestVideo?.title ?? locals.noVideoTitle,
                  trailing: menuData == null
                      ? null
                      : VideoOptionsButton(
                          video: menuData,
                          hideGoToChannel: !subscribeRowVisible,
                        ),
                ),

                kHeightBox5,

                // * views row
                ViewRowWidget(
                  views: latestVideo?.viewCount ?? 0,
                  uploadedDate:
                      '${latestVideo?.published ?? locals.noUploadDate}',
                ),

                kHeightBox10,

                // * channel info row
                subscribeRowVisible
                    ? GestureDetector(
                        onTap: () => context.goNamed('channel',
                            pathParameters: {'channelId': channelId},
                            queryParameters: {'avatarUrl': authorUrl}),
                        child: SubscribeRowWidget(
                          uploaderUrl: authorUrl ?? '',
                          uploader:
                              latestVideo?.author ?? locals.noUploaderName,
                          isVerified: latestVideo?.authorVerified,
                          subscribed: isSubscribed,
                          onSubscribeTap: onSubscribeTap,
                        ),
                      )
                    : const SizedBox(),
              ],
            ),
          )
        ],
      ),
    );
  }
}
