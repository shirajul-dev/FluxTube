import 'package:flutter/material.dart';
import 'package:fluxtube/core/youtube_theme.dart';

/// Authentic YouTube-style red rounded play button mark paired with tight
/// condensed wordmark for the top bar.
class YtBrandWordmark extends StatelessWidget {
  const YtBrandWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final textColor = YtColors.textPrimary(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 21,
          decoration: BoxDecoration(
            color: YtColors.red,
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.play_arrow_rounded,
            color: Colors.white,
            size: 18,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          'FluxTube',
          style: TextStyle(
            color: textColor,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}

/// Official YouTube Shorts geometric lightning-S icon drawn cleanly via
/// [CustomPainter] so it stays sharp at every density in outline or filled form.
class YtShortsIcon extends StatelessWidget {
  const YtShortsIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  final double size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.white;
    return CustomPaint(
      size: Size.square(size),
      painter: _YtShortsPainter(color: resolved, filled: filled),
    );
  }
}

class _YtShortsPainter extends CustomPainter {
  const _YtShortsPainter({required this.color, required this.filled});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Rounded capsule S-bolt silhouette matching official YouTube Shorts icon
    final bodyPath = Path()
      ..moveTo(w * 0.62, h * 0.12)
      ..lineTo(w * 0.28, h * 0.31)
      ..cubicTo(w * 0.16, h * 0.38, w * 0.16, h * 0.54, w * 0.29, h * 0.60)
      ..lineTo(w * 0.37, h * 0.63)
      ..lineTo(w * 0.27, h * 0.69)
      ..cubicTo(w * 0.16, h * 0.75, w * 0.18, h * 0.90, w * 0.31, h * 0.90)
      ..cubicTo(w * 0.35, h * 0.90, w * 0.39, h * 0.89, w * 0.43, h * 0.87)
      ..lineTo(w * 0.72, h * 0.70)
      ..cubicTo(w * 0.84, h * 0.63, w * 0.84, h * 0.46, w * 0.71, h * 0.40)
      ..lineTo(w * 0.63, h * 0.37)
      ..lineTo(w * 0.73, h * 0.31)
      ..cubicTo(w * 0.84, h * 0.25, w * 0.82, h * 0.10, w * 0.69, h * 0.10)
      ..cubicTo(w * 0.66, h * 0.10, w * 0.64, h * 0.11, w * 0.62, h * 0.12)
      ..close();

    final playPath = Path()
      ..moveTo(w * 0.44, h * 0.39)
      ..lineTo(w * 0.63, h * 0.50)
      ..lineTo(w * 0.44, h * 0.61)
      ..close();

    if (filled) {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        playPath,
        Paint()
          ..color = color.computeLuminance() > 0.5 ? Colors.black : Colors.white
          ..style = PaintingStyle.fill,
      );
    } else {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.072
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        playPath,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _YtShortsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}

/// Official YouTube Subscriptions icon (stacked horizontal bars above play box).
class YtSubscriptionsIcon extends StatelessWidget {
  const YtSubscriptionsIcon({
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
  });

  final double size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.white;
    return Icon(
      filled ? Icons.subscriptions : Icons.subscriptions_outlined,
      size: size,
      color: resolved,
    );
  }
}

/// Circular profile avatar used in the YouTube bottom nav "You" slot and
/// profile headers, deriving a clean distinct initial & tone per profile.
class YtProfileAvatar extends StatelessWidget {
  const YtProfileAvatar({
    super.key,
    required this.profileName,
    this.size = 26,
    this.isActive = false,
  });

  final String profileName;
  final double size;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final initial = profileName.trim().isEmpty
        ? 'F'
        : profileName.trim().substring(0, 1).toUpperCase();
    final ringColor = YtColors.textPrimary(context);
    final bgColor = _colorForProfile(profileName);

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(isActive ? 1.5 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: isActive ? Border.all(color: ringColor, width: 1.8) : null,
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bgColor,
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.48,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  static Color _colorForProfile(String name) {
    const palette = [
      Color(0xFF9C27B0),
      Color(0xFF1976D2),
      Color(0xFF00897B),
      Color(0xFFE65100),
      Color(0xFFC2185B),
      Color(0xFF512DA8),
    ];
    final hash = name.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return palette[hash % palette.length];
  }
}
