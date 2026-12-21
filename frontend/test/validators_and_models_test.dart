import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:evolio/core/storage/local_preferences_service.dart';
import 'package:evolio/core/utils/date_utils.dart';
import 'package:evolio/core/validators/form_validators.dart';
import 'package:evolio/shared/models/food_analysis_model.dart';

void main() {
  group('FormValidators', () {
    test('validates fullName boundaries and rejects whitespace-only', () {
      expect(FormValidators.fullName('  '), isNotNull);
      expect(FormValidators.fullName('A'), isNotNull);
      expect(FormValidators.fullName('Ayush Sharma'), isNull);
    });

    test('validates email and password without trimming password spaces', () {
      expect(FormValidators.email('invalid'), isNotNull);
      expect(FormValidators.email('ayush@example.com'), isNull);
      expect(FormValidators.email('ayush2133.evolio.in'), isNotNull);
      expect(FormValidators.loginEmail('ayush2133.evolio.in'), isNull);
      expect(FormValidators.loginEmail('ayush@example.com'), isNull);
      expect(FormValidators.newPassword('1234567'), isNotNull);
      expect(FormValidators.newPassword('  valid pass  '), isNull);
      expect(
        FormValidators.confirmPassword('  valid pass  ', '  valid pass  '),
        isNull,
      );
      expect(FormValidators.confirmPassword('mismatch', '  valid pass  '), isNotNull);
    });

    test('validates plan durations and task reminder time', () {
      expect(FormValidators.customDuration('0'), isNotNull);
      expect(FormValidators.customDuration('-1'), isNotNull);
      expect(FormValidators.customDuration('7.5'), isNotNull);
      expect(FormValidators.customDuration('366'), isNotNull);
      expect(FormValidators.customDuration('45'), isNull);

      expect(FormValidators.reminderTime(null, enabled: true), isNotNull);
      expect(FormValidators.reminderTime('25:00', enabled: true), isNotNull);
      expect(FormValidators.reminderTime('17:30', enabled: true), isNull);
      expect(FormValidators.reminderTime(null, enabled: false), isNull);
    });
  });

  group('Date and Nutrition Calculations', () {
    test('calculates inclusive end date', () {
      final start = DateTime(2026, 12, 14);
      final end = EvolioDateUtils.calculateInclusiveEndDate(start, 30);
      expect(EvolioDateUtils.toIsoDate(end), '2027-01-12');
    });

    test('scales FoodAnalysisItem nutrition proportionally', () {
      const item = FoodAnalysisItem(
        name: 'Boiled Egg',
        quantity: 2,
        unit: 'piece',
        weightGrams: 100,
        calories: 156,
        proteinGrams: 12.6,
        carbsGrams: 1.2,
        fatGrams: 10.6,
      );
      final scaled = item.scaleProportionally(
        newQuantity: 5,
        newUnit: 'piece',
        newWeightGrams: 250,
      );
      expect(scaled.calories, 390);
      expect(scaled.proteinGrams, 31.5);
      expect(scaled.weightGrams, 250);
    });
  });

  group('App Tour Auto-Start Gating', () {
    test('only auto-starts for newly registered users until dismissed', () async {
      SharedPreferences.setMockInitialValues({});
      final sp = await SharedPreferences.getInstance();
      final prefs = LocalPreferencesService(sp);

      // Existing / returning users never have pending flag set.
      expect(prefs.shouldAutoStartAppTour('existing-user'), isFalse);

      // Newly registered user gets pending flag.
      await prefs.setAppTourPending('new-user', true);
      expect(prefs.shouldAutoStartAppTour('new-user'), isTrue);

      // Dismissing clears pending and marks completed.
      await prefs.setAppTourPending('new-user', false);
      await prefs.setAppTourCompleted('new-user', true);
      expect(prefs.shouldAutoStartAppTour('new-user'), isFalse);

      // Even if pending were set again after completion, completed prevents auto-start.
      await prefs.setAppTourPending('new-user', true);
      expect(prefs.shouldAutoStartAppTour('new-user'), isFalse);
    });
  });
}
