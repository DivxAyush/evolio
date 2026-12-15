import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../core/utils/date_utils.dart';

class ReminderToggle extends StatelessWidget {
  const ReminderToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.title = 'Daily reminder',
    this.subtitle = 'Get reminded during your plan.',
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Row(
      children: [
        Icon(LucideIcons.bell, size: 19, color: colors.secondaryText),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeTrackColor: colors.accent,
          activeThumbColor: colors.accentText,
        ),
      ],
    );
  }
}

class ReminderTimePicker extends StatelessWidget {
  const ReminderTimePicker({
    super.key,
    required this.hhmm,
    required this.onSelected,
    this.errorText,
  });

  final String? hhmm;
  final ValueChanged<String> onSelected;
  final String? errorText;

  Future<void> _pickTime(BuildContext context) async {
    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    if (hhmm != null && hhmm!.contains(':')) {
      final parts = hhmm!.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        initial = TimeOfDay(hour: h, minute: m);
      }
    }

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      final formatted =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      onSelected(formatted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => _pickTime(context),
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: colors.elevatedSurface,
              borderRadius: BorderRadius.circular(AppRadii.input),
              border: Border.all(
                color: errorText != null ? colors.failure : colors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.clock, size: 18, color: colors.secondaryText),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    EvolioDateUtils.formatDisplayTime(hhmm),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: colors.mutedText,
                ),
              ],
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.failure,
                ),
          ),
        ],
      ],
    );
  }
}
