import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluxtube/application/settings/settings_bloc.dart';
import 'package:fluxtube/core/youtube_theme.dart';
import 'package:fluxtube/generated/l10n.dart';
import 'package:fluxtube/presentation/youtube_ui/yt_icons.dart';

/// Official YouTube Android flat bottom navigation bar matching Screenshot 2:
/// pure `#0F0F0F` / `#FFFFFF` bar, crisp `0.5dp` top hairline, Home, Shorts,
/// Subscriptions, and circular profile avatar ("You") with active ring.
class YtBottomNavBar extends StatelessWidget {
  const YtBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const double barHeight = 56;

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final locals = S.of(context);
    final bg = YtColors.bg(context);
    final fg = YtColors.textPrimary(context);
    final muted = YtColors.textSecondary(context);
    final divider = YtColors.divider(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      height: barHeight + bottomInset,
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: bg,
        border: Border(top: BorderSide(color: divider, width: 0.6)),
      ),
      child: Row(
        children: [
          _YtNavItem(
            selected: currentIndex == 0,
            label: locals.home,
            selectedColor: fg,
            unselectedColor: muted,
            icon: Icon(
              currentIndex == 0 ? Icons.home_filled : Icons.home_outlined,
              size: 25,
              color: currentIndex == 0 ? fg : muted,
            ),
            onTap: () => onTap(0),
          ),
          _YtNavItem(
            selected: currentIndex == 1,
            label: locals.shorts,
            selectedColor: fg,
            unselectedColor: muted,
            icon: YtShortsIcon(
              size: 24,
              filled: currentIndex == 1,
              color: currentIndex == 1 ? fg : muted,
            ),
            onTap: () => onTap(1),
          ),
          _YtNavItem(
            selected: currentIndex == 2,
            label: locals.subscriptions,
            selectedColor: fg,
            unselectedColor: muted,
            icon: YtSubscriptionsIcon(
              size: 23,
              filled: currentIndex == 2,
              color: currentIndex == 2 ? fg : muted,
            ),
            onTap: () => onTap(2),
          ),
          BlocSelector<SettingsBloc, SettingsState, String>(
            selector: (s) => s.currentProfile,
            builder: (context, profileName) {
              return _YtNavItem(
                selected: currentIndex == 3,
                label: locals.youTab,
                selectedColor: fg,
                unselectedColor: muted,
                icon: YtProfileAvatar(
                  profileName: profileName,
                  size: 24,
                  isActive: currentIndex == 3,
                ),
                onTap: () => onTap(3),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _YtNavItem extends StatelessWidget {
  const _YtNavItem({
    required this.selected,
    required this.label,
    required this.icon,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final Widget icon;
  final Color selectedColor;
  final Color unselectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? selectedColor : unselectedColor,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
