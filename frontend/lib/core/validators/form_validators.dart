class FormValidators {
  FormValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _loginIdentifierRegex = RegExp(
    r'^(?:[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}|[A-Za-z0-9._\-]+\.[A-Za-z]{2,})$',
  );
  static final RegExp _hhmmRegex = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  static String? fullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Full name is required.';
    if (trimmed.length < 2) return 'Full name must be at least 2 characters.';
    if (trimmed.length > 60) return 'Full name must be at most 60 characters.';
    return null;
  }

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email address is required.';
    if (trimmed.length > 254) return 'Email address is too long.';
    if (!_emailRegex.hasMatch(trimmed)) return 'Please enter a valid email address.';
    return null;
  }

  static String? loginEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Email or ID is required.';
    if (trimmed.length > 254) return 'Email or ID is too long.';
    if (!_loginIdentifierRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    if (value.length > 128) return 'Password is too long.';
    return null;
  }

  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    if (value.length < 8) return 'Password must be at least 8 characters.';
    if (value.length > 128) return 'Password must be at most 128 characters.';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Please confirm your password.';
    if (value != password) return 'Passwords do not match.';
    return null;
  }

  static String? planName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Plan name is required.';
    if (trimmed.length < 3) return 'Plan name must contain at least 3 characters.';
    if (trimmed.length > 60) return 'Plan name must be at most 60 characters.';
    return null;
  }

  static String? planDescription(String? value) {
    if (value != null && value.trim().length > 500) {
      return 'Description must be at most 500 characters.';
    }
    return null;
  }

  static String? customDuration(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Duration is required.';
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a whole number of days.';
    if (parsed < 1) return 'Duration must be at least 1 day.';
    if (parsed > 365) return 'Duration cannot exceed 365 days.';
    return null;
  }

  static String? taskName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Task name is required.';
    if (trimmed.length < 2) return 'Task name must contain at least 2 characters.';
    if (trimmed.length > 80) return 'Task name must be at most 80 characters.';
    return null;
  }

  static String? taskTag(String? value) {
    if (value != null && value.trim().length > 30) {
      return 'Tag must be at most 30 characters.';
    }
    return null;
  }

  static String? taskDetails(String? value) {
    if (value != null && value.trim().length > 1000) {
      return 'Details must be at most 1,000 characters.';
    }
    return null;
  }

  static String? optionalNutrient(String? value, {required String label, required double max}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final numVal = double.tryParse(trimmed);
    if (numVal == null || !numVal.isFinite) return 'Enter a valid number.';
    if (numVal < 0) return '$label cannot be negative.';
    if (numVal > max) return '$label cannot exceed ${max.toInt()}.';
    return null;
  }

  static String? reminderTime(String? value, {required bool enabled}) {
    if (!enabled) return null;
    if (value == null || !_hhmmRegex.hasMatch(value)) {
      return 'Select a valid reminder time.';
    }
    return null;
  }

  static String? positiveQuantity(String? value) {
    final numVal = double.tryParse(value?.trim() ?? '');
    if (numVal == null || !numVal.isFinite || numVal <= 0) {
      return 'Quantity must be greater than zero.';
    }
    if (numVal > 1000) return 'Quantity is too large.';
    return null;
  }

  static String? edibleWeight(String? value) {
    final numVal = double.tryParse(value?.trim() ?? '');
    if (numVal == null || !numVal.isFinite || numVal <= 0) {
      return 'Weight must be greater than zero.';
    }
    if (numVal > 5000) return 'Weight cannot exceed 5,000 grams.';
    return null;
  }
}
