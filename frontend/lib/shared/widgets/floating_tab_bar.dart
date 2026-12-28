import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import 'evo_brand_marks.dart';
import 'pro_upgrade_gate.dart';

class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    this.tabKeys,
    this.badgedIndices = const <int>{},
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final List<GlobalKey>? tabKeys;
  final Set<int> badgedIndices;

  static const _items = [
    (icon: LucideIcons.house, label: 'Home'),
    (icon: LucideIcons.listChecks, label: 'Tasks'),
    (icon: LucideIcons.scanLine, label: 'EvoBite AI'),
    (icon: LucideIcons.flame, label: 'Nutrition'),
    (icon: LucideIcons.userRound, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Container(
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: colors.navigation,
            borderRadius: BorderRadius.circular(AppRadii.capsule),
            border: Border.all(
              color: colors.isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : colors.border,
            ),
            boxShadow: colors.isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: const Color(0xFF4A3728).withValues(alpha: 0.10),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final selected = index == currentIndex;
              final iconColor = selected
                  ? colors.accentText
                  : (colors.isDark
                      ? colors.mutedText
                      : colors.secondaryText);
              return Semantics(
                button: true,
                selected: selected,
                label: item.label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(index),
                  child: SizedBox(
                    key: (tabKeys != null && index < tabKeys!.length)
                        ? tabKeys![index]
                        : null,
                    width: 52,
                    height: 52,
                    child: Center(
                      child: ProDotBadge(
                        show: badgedIndices.contains(index),
                        top: 2,
                        right: 2,
                        borderColor: colors.navigation,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: selected ? colors.accent : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: index == 2
                                ? EvoBiteLogo(size: 21, color: iconColor)
                                : Icon(
                                    item.icon,
                                    size: 21,
                                    color: iconColor,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
