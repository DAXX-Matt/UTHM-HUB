class Validators {
  static final RegExp _email = RegExp(r'^[\w.\-+]+@[\w\-]+\.[\w.\-]+$');

  static String? email(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Email tidak boleh kosong';
    if (!_email.hasMatch(v)) return 'Format email tidak valid';
    return null; // gmail/yahoo/outlook/dll semua diterima
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password tidak boleh kosong';
    if (v.length < 6) return 'Password minimal 6 karakter';
    return null;
  }

  static String? notEmpty(String? value, String field) {
    if ((value ?? '').trim().isEmpty) return '$field tidak boleh kosong';
    return null;
  }
}
