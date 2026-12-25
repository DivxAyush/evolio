import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../evobite_ai/evobite_model.dart';

class NutritionCard extends StatelessWidget {
  const NutritionCard({
    super.key,
    required this.calories,
    this.label = 'Total energy',
  });

  final int calories;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: colors.progressCard,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.progressCardText.withValues(alpha: 0.72),
                ),
          ),
          const SizedBox(height: 4),
          Text(
            '$calories kcal',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: colors.isDark ? colors.accent : colors.progressCardText,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class NutritionRing extends StatelessWidget {
  const NutritionRing({
    super.key,
    required this.label,
    required this.valueText,
    required this.icon,
    this.accentColor,
  });

  final String label;
  final String valueText;
  final IconData icon;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Column(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: (accentColor ?? colors.success).withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 15,
              color: accentColor ?? colors.success,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            valueText,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.secondaryText,
                ),
          ),
        ],
      ),
    );
  }
}

class FoodItemCard extends StatelessWidget {
  const FoodItemCard({
    super.key,
    required this.item,
    required this.onEditQuantity,
    this.onRemove,
  });

  final FoodAnalysisItem item;
  final VoidCallback onEditQuantity;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final qtyStr = item.quantity == item.quantity.roundToDouble()
        ? item.quantity.toInt().toString()
        : item.quantity.toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 15,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$qtyStr ${item.unit} · ${item.weightGrams.round()}g · ${item.calories.round()} kcal',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 3),
                Text(
                  'P ${item.proteinGrams.toStringAsFixed(1)}g · C ${item.carbsGrams.toStringAsFixed(1)}g · F ${item.fatGrams.toStringAsFixed(1)}g',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onEditQuantity,
            icon: Icon(
              LucideIcons.pencil,
              size: 17,
              color: colors.secondaryText,
            ),
            tooltip: 'Edit quantity',
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              icon: Icon(
                LucideIcons.trash2,
                size: 17,
                color: colors.failure,
              ),
              tooltip: 'Remove item',
            ),
        ],
      ),
    );
  }
}
