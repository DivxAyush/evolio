class AppConstants {
  AppConstants._();

  static const String brandWordmark = 'evolio.';
  static const String tagline = 'Become better. Every day.';
  static const String philosophy = 'Plan. Follow. Achieve.';
  static const String developerCredit = 'By Trivon.';
  static const String appVersion = '1.0.0';
  static const String termsOfUseUrl = 'https://evolio.in/terms';
  static const String privacyPolicyUrl = 'https://evolio.in/privacy';

  static const List<int> presetPlanDurations = [7, 15, 21, 30, 60, 90];
  static const int maxPlanDurationDays = 365;
  static const int maxImageSizeBytes = 5 * 1024 * 1024;
  static const int maxImageDimension = 1280;

  static const List<String> supportedFoodUnits = [
    'piece',
    'pieces',
    'serving',
    'servings',
    'bowl',
    'bowls',
    'cup',
    'cups',
    'plate',
    'plates',
    'glass',
    'glasses',
    'slice',
    'slices',
    'tbsp',
    'tsp',
    'g',
    'kg',
    'ml',
    'l',
    'oz',
  ];
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

class AppRadii {
  AppRadii._();

  static const double card = 20;
  static const double thumbnail = 14;
  static const double input = 14;
  static const double button = 18;
  static const double bottomSheet = 28;
  static const double capsule = 999;
}
