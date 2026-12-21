class AppValidators {
  AppValidators._();

  static String? requiredText(String? value, {String field = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$field is required';
    }
    return null;
  }

  static String? nonNegativeNumber(
    String? value, {
    String field = 'Value',
    bool required = true,
  }) {
    if (value == null || value.trim().isEmpty) {
      return required ? '$field is required' : null;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return 'Enter a valid number';
    }
    if (parsed < 0) {
      return '$field cannot be negative';
    }
    return null;
  }

  static String? positiveNumber(
    String? value, {
    String field = 'Value',
    bool required = true,
  }) {
    if (value == null || value.trim().isEmpty) {
      return required ? '$field is required' : null;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return 'Enter a valid number';
    }
    if (parsed <= 0) {
      return '$field must be greater than 0';
    }
    return null;
  }
}
