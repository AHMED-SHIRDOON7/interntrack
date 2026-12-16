/// Form validators (Somali messages). Each returns null when valid.
class V {
  V._();

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _phone = RegExp(r'^\+?[0-9 ]{7,16}$');

  static String? required(String? v, [String label = 'This field']) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required';
    return _email.hasMatch(v.trim()) ? null : 'Enter a valid email (e.g. name@mail.com)';
  }

  static String? phone(String? v) {
    if (v == null || v.trim().isEmpty) return 'Phone number is required';
    return _phone.hasMatch(v.trim()) ? null : 'Enter a valid phone number (7–16 digits)';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    return v.length < 6 ? 'At least 6 characters' : null;
  }

  static String? Function(String?) confirm(String Function() other) =>
      (v) => (v ?? '') != other() ? 'Passwords do not match' : null;

  static String? gpa(String? v, {bool required = false}) {
    if (v == null || v.trim().isEmpty) return required ? 'GPA is required' : null;
    final g = double.tryParse(v.trim());
    return (g == null || g < 0 || g > 4) ? 'GPA must be between 0 and 4' : null;
  }

  static String? minLength(String? v, int n, [String label = 'This text']) {
    if (v == null || v.trim().isEmpty) return '$label is required';
    return v.trim().length < n ? '$label must be at least $n characters' : null;
  }

  static String? intRange(String? v, int min, int max, [String label = 'This value']) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return '$label must be a number';
    return (n < min || n > max) ? '$label must be between $min and $max' : null;
  }

  static String? url(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return v.contains('.') && !v.contains(' ') ? null : 'Enter a valid website (e.g. www.company.so)';
  }
}
