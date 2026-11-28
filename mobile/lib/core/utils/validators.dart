/// Validateurs de formulaires (confort utilisateur).
///
/// Ils reprennent les règles du backend, qui reste l'autorité : toute donnée est
/// revalidée côté serveur.
class Validators {
  const Validators._();

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _phone = RegExp(r'^\+?[0-9 .-]{8,20}$');
  static final _password = RegExp(r'^(?=.*[A-Za-z])(?=.*\d).{8,72}$');

  static String? required(String? value, [String label = 'Ce champ']) =>
      (value == null || value.trim().isEmpty) ? '$label est obligatoire.' : null;

  static String? email(String? value, {bool optional = false}) {
    if (value == null || value.trim().isEmpty) return optional ? null : "L'email est obligatoire.";
    return _email.hasMatch(value.trim()) ? null : 'Adresse email invalide.';
  }

  static String? phone(String? value, {bool optional = false}) {
    if (value == null || value.trim().isEmpty) return optional ? null : 'Le téléphone est obligatoire.';
    return _phone.hasMatch(value.trim()) ? null : 'Numéro de téléphone invalide.';
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Le mot de passe est obligatoire.';
    return _password.hasMatch(value)
        ? null
        : '8 caractères minimum, dont au moins une lettre et un chiffre.';
  }

  static String? Function(String?) confirm(String Function() original) =>
      (value) => value == original() ? null : 'Les mots de passe ne correspondent pas.';

  /// Montant strictement positif, 2 décimales maximum (virgule ou point accepté).
  static String? amount(String? value, {double? max}) {
    if (value == null || value.trim().isEmpty) return 'Le montant est obligatoire.';
    final parsed = parseAmount(value);
    if (parsed == null) return 'Montant invalide.';
    if (parsed <= 0) return 'Le montant doit être strictement positif.';
    if (!RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(value.trim())) return '2 décimales maximum.';
    if (max != null && parsed > max + 0.000001) return 'Le montant dépasse le reste à payer.';
    return null;
  }

  static double? parseAmount(String value) => double.tryParse(value.trim().replaceAll(',', '.'));

  static String? Function(String?) maxLength(int max) =>
      (value) => (value != null && value.length > max) ? '$max caractères maximum.' : null;

  /// Combine plusieurs validateurs (le premier message d'erreur l'emporte).
  static String? Function(String?) all(List<String? Function(String?)> validators) => (value) {
        for (final v in validators) {
          final error = v(value);
          if (error != null) return error;
        }
        return null;
      };
}
