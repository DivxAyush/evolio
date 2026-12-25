class FoodAnalysisItem {
  const FoodAnalysisItem({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.weightGrams,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  final String name;
  final double quantity;
  final String unit;
  final double weightGrams;
  final double calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;

  FoodAnalysisItem scaleProportionally({
    required double newQuantity,
    required String newUnit,
    required double newWeightGrams,
  }) {
    final ratio = weightGrams > 0
        ? newWeightGrams / weightGrams
        : (quantity > 0 ? newQuantity / quantity : 1.0);
    return FoodAnalysisItem(
      name: name,
      quantity: newQuantity,
      unit: newUnit,
      weightGrams: newWeightGrams,
      calories: (calories * ratio).roundToDouble(),
      proteinGrams: ((proteinGrams * ratio) * 10).roundToDouble() / 10,
      carbsGrams: ((carbsGrams * ratio) * 10).roundToDouble() / 10,
      fatGrams: ((fatGrams * ratio) * 10).roundToDouble() / 10,
    );
  }

  factory FoodAnalysisItem.fromJson(Map<String, dynamic> json) {
    return FoodAnalysisItem(
      name: (json['name'] as String?) ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
      unit: (json['unit'] as String?) ?? 'serving',
      weightGrams: (json['weightGrams'] as num?)?.toDouble() ?? 100,
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble() ?? 0,
      fatGrams: (json['fatGrams'] as num?)?.toDouble() ?? 0,
    );
  }
}

class FoodAnalysisTotals {
  const FoodAnalysisTotals({
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.weightGrams,
  });

  final int calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final int weightGrams;

  factory FoodAnalysisTotals.fromItems(List<FoodAnalysisItem> items) {
    double cal = 0;
    double p = 0;
    double c = 0;
    double f = 0;
    double w = 0;
    for (final item in items) {
      cal += item.calories;
      p += item.proteinGrams;
      c += item.carbsGrams;
      f += item.fatGrams;
      w += item.weightGrams;
    }
    return FoodAnalysisTotals(
      calories: cal.round(),
      proteinGrams: (p * 10).round() / 10,
      carbsGrams: (c * 10).round() / 10,
      fatGrams: (f * 10).round() / 10,
      weightGrams: w.round(),
    );
  }

  factory FoodAnalysisTotals.fromJson(Map<String, dynamic> json) {
    return FoodAnalysisTotals(
      calories: (json['calories'] as num?)?.round() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble() ?? 0,
      fatGrams: (json['fatGrams'] as num?)?.toDouble() ?? 0,
      weightGrams: (json['weightGrams'] as num?)?.round() ?? 0,
    );
  }
}

class AiQuota {
  const AiQuota({
    required this.dailyLimit,
    required this.usedToday,
    required this.remainingToday,
  });

  final int dailyLimit;
  final int usedToday;
  final int remainingToday;

  factory AiQuota.fromJson(Map<String, dynamic> json) {
    return AiQuota(
      dailyLimit: (json['dailyLimit'] as num?)?.toInt() ?? 3,
      usedToday: (json['usedToday'] as num?)?.toInt() ?? 0,
      remainingToday: (json['remainingToday'] as num?)?.toInt() ?? 3,
    );
  }
}

class FoodAnalysisResult {
  const FoodAnalysisResult({
    required this.mealName,
    required this.totals,
    required this.foodItems,
    required this.notes,
    this.quota,
  });

  final String mealName;
  final FoodAnalysisTotals totals;
  final List<FoodAnalysisItem> foodItems;
  final List<String> notes;
  final AiQuota? quota;

  FoodAnalysisResult copyWithItems(List<FoodAnalysisItem> updatedItems) {
    return FoodAnalysisResult(
      mealName: mealName,
      totals: FoodAnalysisTotals.fromItems(updatedItems),
      foodItems: updatedItems,
      notes: notes,
      quota: quota,
    );
  }

  factory FoodAnalysisResult.fromJson(Map<String, dynamic> json) {
    final itemsRaw = (json['foodItems'] as List?) ?? [];
    final items = itemsRaw
        .whereType<Map<String, dynamic>>()
        .map(FoodAnalysisItem.fromJson)
        .toList();
    final totalsRaw = json['totals'] as Map<String, dynamic>?;
    final quotaRaw = json['quota'] as Map<String, dynamic>?;
    final notesRaw = (json['notes'] as List?) ?? [];

    return FoodAnalysisResult(
      mealName: (json['mealName'] as String?) ?? 'Scanned Meal',
      totals: totalsRaw != null
          ? FoodAnalysisTotals.fromJson(totalsRaw)
          : FoodAnalysisTotals.fromItems(items),
      foodItems: items,
      notes: notesRaw.whereType<String>().toList(),
      quota: quotaRaw != null ? AiQuota.fromJson(quotaRaw) : null,
    );
  }
}
