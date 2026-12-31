class NutritionTargets {
  const NutritionTargets({
    this.configured = false,
    this.isCustomTargets = false,
    this.heightCm,
    this.weightKg,
    this.age,
    this.gender,
    this.fitnessGoal,
    this.maintenanceCalories = 2000,
    this.autoCalories = 2000,
    this.autoProteinGrams = 100,
    this.targetCalories = 2000,
    this.targetProteinGrams = 100,
    this.targetCarbsGrams = 225,
    this.targetFatGrams = 65,
  });

  final bool configured;
  final bool isCustomTargets;
  final double? heightCm;
  final double? weightKg;
  final int? age;
  final String? gender;
  final String? fitnessGoal; // GAIN, LOSS, MAINTAIN
  final int maintenanceCalories;
  final int autoCalories;
  final int autoProteinGrams;
  final int targetCalories;
  final int targetProteinGrams;
  final int targetCarbsGrams;
  final int targetFatGrams;

  String get goalLabel => switch (fitnessGoal) {
        'GAIN' => 'Weight Gain',
        'LOSS' => 'Weight Loss',
        'MAINTAIN' => 'Maintain',
        _ => 'Not Set',
      };

  factory NutritionTargets.fromJson(Map<String, dynamic> json) {
    final targetCal = (json['targetCalories'] as num?)?.toInt() ?? 2000;
    final targetPro = (json['targetProteinGrams'] as num?)?.toInt() ?? 100;
    return NutritionTargets(
      configured: (json['configured'] as bool?) ?? false,
      isCustomTargets: (json['isCustomTargets'] as bool?) ?? false,
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      age: (json['age'] as num?)?.toInt(),
      gender: json['gender'] as String?,
      fitnessGoal: json['fitnessGoal'] as String?,
      maintenanceCalories:
          (json['maintenanceCalories'] as num?)?.toInt() ?? 2000,
      autoCalories: (json['autoCalories'] as num?)?.toInt() ?? targetCal,
      autoProteinGrams:
          (json['autoProteinGrams'] as num?)?.toInt() ?? targetPro,
      targetCalories: targetCal,
      targetProteinGrams: targetPro,
      targetCarbsGrams: (json['targetCarbsGrams'] as num?)?.toInt() ?? 225,
      targetFatGrams: (json['targetFatGrams'] as num?)?.toInt() ?? 65,
    );
  }
}

class UserPreferences {
  const UserPreferences({
    this.themePreference = 'DARK',
    this.notificationsEnabled = true,
    this.taskRemindersEnabled = true,
    this.dailyReminderEnabled = false,
    this.dailyReminderTime = '22:00',
    this.notificationPrivacy = false,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
  });

  final String themePreference;
  final bool notificationsEnabled;
  final bool taskRemindersEnabled;
  final bool dailyReminderEnabled;
  final String dailyReminderTime;
  final bool notificationPrivacy;
  final bool soundEnabled;
  final bool vibrationEnabled;

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      themePreference: (json['themePreference'] as String?) ?? 'DARK',
      notificationsEnabled: (json['notificationsEnabled'] as bool?) ?? true,
      taskRemindersEnabled: (json['taskRemindersEnabled'] as bool?) ?? true,
      dailyReminderEnabled: (json['dailyReminderEnabled'] as bool?) ?? false,
      dailyReminderTime: (json['dailyReminderTime'] as String?) ?? '22:00',
      notificationPrivacy: (json['notificationPrivacy'] as bool?) ?? false,
      soundEnabled: (json['soundEnabled'] as bool?) ?? true,
      vibrationEnabled: (json['vibrationEnabled'] as bool?) ?? true,
    );
  }

  UserPreferences copyWith({
    String? themePreference,
    bool? notificationsEnabled,
    bool? taskRemindersEnabled,
    bool? dailyReminderEnabled,
    String? dailyReminderTime,
    bool? notificationPrivacy,
    bool? soundEnabled,
    bool? vibrationEnabled,
  }) {
    return UserPreferences(
      themePreference: themePreference ?? this.themePreference,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      taskRemindersEnabled: taskRemindersEnabled ?? this.taskRemindersEnabled,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      dailyReminderTime: dailyReminderTime ?? this.dailyReminderTime,
      notificationPrivacy: notificationPrivacy ?? this.notificationPrivacy,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    );
  }
}

class UserModel {
  const UserModel({
    required this.id,
    this.userCode,
    required this.fullName,
    required this.email,
    required this.timezone,
    this.role = 'USER',
    this.isPro = false,
    this.webPortalAccess = false,
    this.proExpiresAt,
    this.profileMediaId,
    this.heightCm,
    this.weightKg,
    this.age,
    this.gender,
    this.fitnessGoal,
    this.nutritionTargets = const NutritionTargets(),
    this.preferences = const UserPreferences(),
  });

  final String id;
  final String? userCode;
  final String fullName;
  final String email;
  final String timezone;
  final String role;
  final bool isPro;
  final bool webPortalAccess;
  final DateTime? proExpiresAt;
  final String? profileMediaId;
  final double? heightCm;
  final double? weightKg;
  final int? age;
  final String? gender;
  final String? fitnessGoal;
  final NutritionTargets nutritionTargets;
  final UserPreferences preferences;

  bool get isAdmin => role == 'ADMIN';

  bool get isProActive =>
      !isAdmin &&
      isPro &&
      (proExpiresAt == null || proExpiresAt!.isAfter(DateTime.now()));

  String get proActivationKey =>
      proExpiresAt?.toUtc().toIso8601String() ?? 'unlimited';

  bool get hasWebPortalAccess =>
      isAdmin || isProActive || webPortalAccess;

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : fullName;
  }

  String? get profileMediaContentPath =>
      profileMediaId != null ? '/media/$profileMediaId/content' : null;

  bool get hasBodyProfile =>
      heightCm != null && weightKg != null && fitnessGoal != null;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final prefsRaw = json['preferences'];
    final targetsRaw = json['nutritionTargets'];
    final rawExpiry = json['proExpiresAt'] as String?;
    return UserModel(
      id: (json['id'] as String?) ?? '',
      userCode: json['userCode'] as String?,
      fullName: (json['fullName'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      timezone: (json['timezone'] as String?) ?? 'Asia/Kolkata',
      role: (json['role'] as String?) ?? 'USER',
      isPro: (json['isPro'] as bool?) ?? false,
      webPortalAccess: (json['webPortalAccess'] as bool?) ?? false,
      proExpiresAt: rawExpiry != null ? DateTime.tryParse(rawExpiry) : null,
      profileMediaId: json['profileMediaId'] as String?,
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      age: (json['age'] as num?)?.toInt(),
      gender: json['gender'] as String?,
      fitnessGoal: json['fitnessGoal'] as String?,
      nutritionTargets: targetsRaw is Map<String, dynamic>
          ? NutritionTargets.fromJson(targetsRaw)
          : const NutritionTargets(),
      preferences: prefsRaw is Map<String, dynamic>
          ? UserPreferences.fromJson(prefsRaw)
          : const UserPreferences(),
    );
  }

  UserModel copyWith({
    String? userCode,
    String? fullName,
    String? timezone,
    String? role,
    bool? isPro,
    bool? webPortalAccess,
    DateTime? proExpiresAt,
    bool clearProExpiry = false,
    String? profileMediaId,
    bool clearProfileMedia = false,
    double? heightCm,
    double? weightKg,
    int? age,
    String? gender,
    String? fitnessGoal,
    NutritionTargets? nutritionTargets,
    UserPreferences? preferences,
  }) {
    return UserModel(
      id: id,
      userCode: userCode ?? this.userCode,
      fullName: fullName ?? this.fullName,
      email: email,
      timezone: timezone ?? this.timezone,
      role: role ?? this.role,
      isPro: isPro ?? this.isPro,
      webPortalAccess: webPortalAccess ?? this.webPortalAccess,
      proExpiresAt: clearProExpiry ? null : (proExpiresAt ?? this.proExpiresAt),
      profileMediaId:
          clearProfileMedia ? null : (profileMediaId ?? this.profileMediaId),
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      fitnessGoal: fitnessGoal ?? this.fitnessGoal,
      nutritionTargets: nutritionTargets ?? this.nutritionTargets,
      preferences: preferences ?? this.preferences,
    );
  }
}
