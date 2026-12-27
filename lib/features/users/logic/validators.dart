abstract final class Validators {
  static String? name(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Indiquez votre prénom.';
    if (text.length > 60) return '60 caractères maximum.';
    return null;
  }

  static String? email(String? value) {
    final ok = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$')
        .hasMatch(value?.trim() ?? '');
    return ok ? null : 'Indiquez une adresse e-mail valide.';
  }

  static String? newPassword(String? value) {
    final text = value ?? '';
    final ok =
        text.length >= 12 &&
        text.contains(RegExp('[A-ZÀ-Þ]')) &&
        text.contains(RegExp('[0-9]'));
    return ok ? null : '12 caractères minimum, une majuscule et un chiffre.';
  }

  static String? required(String? value) =>
      (value ?? '').isEmpty ? 'Ce champ est obligatoire.' : null;
}
