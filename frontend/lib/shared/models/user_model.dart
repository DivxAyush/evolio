class UserPreferences {
  const UserPreferences({
    this.themePreference = 'SYSTEM',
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
      themePreference: (json['themePreference'] as String?) ?? 'SYSTEM',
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
    required this.fullName,
    required this.email,
    required this.timezone,
    this.profileMediaId,
    this.preferences = const UserPreferences(),
  });

  final String id;
  final String fullName;
  final String email;
  final String timezone;
  final String? profileMediaId;
  final UserPreferences preferences;

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : fullName;
  }

  String? get profileMediaContentPath =>
      profileMediaId != null ? '/media/$profileMediaId/content' : null;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final prefsRaw = json['preferences'];
    return UserModel(
      id: (json['id'] as String?) ?? '',
      fullName: (json['fullName'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      timezone: (json['timezone'] as String?) ?? 'Asia/Kolkata',
      profileMediaId: json['profileMediaId'] as String?,
      preferences: prefsRaw is Map<String, dynamic>
          ? UserPreferences.fromJson(prefsRaw)
          : const UserPreferences(),
    );
  }

  UserModel copyWith({
    String? fullName,
    String? timezone,
    String? profileMediaId,
    bool clearProfileMedia = false,
    UserPreferences? preferences,
  }) {
    return UserModel(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email,
      timezone: timezone ?? this.timezone,
      profileMediaId:
          clearProfileMedia ? null : (profileMediaId ?? this.profileMediaId),
      preferences: preferences ?? this.preferences,
    );
  }
}
