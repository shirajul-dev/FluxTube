import 'package:flutter/material.dart';
import 'package:fluxtube/core/youtube_theme.dart';

/// Official YouTube Android horizontal rounded-8 filter chip bar used on
/// Home, Subscriptions, and Library (matching Screenshots 2 & 3).
class YtChipBar extends StatelessWidget {
  const YtChipBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.height = 44,
  });

  final List<YtChipItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final EdgeInsetsGeometry padding;
  final double height;

  @override
  Widget build(BuildContext context) {
    final selectedBg = YtColors.chipSelectedBg(context);
    final selectedFg = YtColors.chipSelectedFg(context);
    final normalBg = YtColors.chipBg(context);
    final normalFg = YtColors.textPrimary(context);

    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          final selected = index == selectedIndex;
          return Center(
            child: Material(
              color: selected ? selectedBg : normalBg,
              borderRadius: BorderRadius.circular(8),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelected(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (item.leadingIcon != null) ...[
                        Icon(
                          item.leadingIcon,
                          size: 16,
                          color: selected ? selectedFg : normalFg,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? selectedFg : normalFg,
                          height: 1.15,
                        ),
                      ),
                      if (item.hasDropdown) ...[
                        const SizedBox(width: 3),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 17,
                          color: selected ? selectedFg : normalFg,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class YtChipItem {
  const YtChipItem({
    required this.label,
    this.leadingIcon,
    this.hasDropdown = false,
  });

  final String label;
  final IconData? leadingIcon;
  final bool hasDropdown;
}
