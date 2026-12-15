import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailingWidget,
    this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailingWidget;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final color = destructive ? colors.failure : colors.primaryText;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: destructive ? colors.failure : colors.secondaryText,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (trailingWidget != null)
              trailingWidget!
            else ...[
              if (trailingText != null) ...[
                Text(
                  trailingText!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(width: 6),
              ],
              if (onTap != null)
                Icon(
                  LucideIcons.chevronRight,
                  size: 17,
                  color: colors.mutedText,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class ThemeSelector extends StatelessWidget {
  const ThemeSelector({
    super.key,
    required this.currentMode,
    required this.onSelect,
  });

  final ThemeMode currentMode;
  final ValueChanged<ThemeMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final options = [
      (mode: ThemeMode.light, label: 'Light', icon: LucideIcons.sun),
      (mode: ThemeMode.dark, label: 'Dark', icon: LucideIcons.moon),
      (mode: ThemeMode.system, label: 'System Default', icon: LucideIcons.monitor),
    ];

    return Column(
      children: options.map((opt) {
        final selected = opt.mode == currentMode;
        final colors = context.evolioColors;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(opt.icon, size: 20, color: colors.primaryText),
          title: Text(
            opt.label,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
          ),
          trailing: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? colors.accent : Colors.transparent,
              border: Border.all(
                color: selected ? colors.accent : colors.mutedText,
                width: 1.5,
              ),
            ),
            alignment: Alignment.center,
            child: selected
                ? Icon(LucideIcons.check, size: 13, color: colors.accentText)
                : null,
          ),
          onTap: () => onSelect(opt.mode),
        );
      }).toList(),
    );
  }
}
