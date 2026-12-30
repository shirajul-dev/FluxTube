import 'package:flutter/material.dart';
import 'package:fluxtube/widgets/thumbnail_image.dart';

/// Seamless 16:9 pre-playback loading placeholder shown on watch screens while
/// stream metadata is still being fetched, before [NewPipeExoPlayer] mounts.
///
/// Displays the video thumbnail behind a subtle dark scrim, a centered circular
/// spinner ring, and an indeterminate accent progress bar along the bottom so
/// there is never a jarring blank black box or layout jump.
class PlayerLoadingPlaceholder extends StatelessWidget {
  const PlayerLoadingPlaceholder({
    super.key,
    this.thumbnailUrl,
    this.accentColor = const Color(0xFFFF525E),
  });

  final String? thumbnailUrl;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty)
              ThumbnailImage(
                url: thumbnailUrl!,
                fit: BoxFit.cover,
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.45, 1],
                  colors: [
                    Color(0x99000000),
                    Color(0x73000000),
                    Color(0xCC000000),
                  ],
                ),
              ),
            ),
            Center(
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                padding: const EdgeInsets.all(15),
                child: const CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: Colors.white,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                minHeight: 3,
                color: accentColor,
                backgroundColor: Colors.white24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
