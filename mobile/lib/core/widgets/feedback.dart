import 'package:material_ui/material_ui.dart';

import '../network/api_exception.dart';
import '../theme/app_colors.dart';

/// Messages de succès et d'erreur, dialogues de confirmation.
class AppFeedback {
  const AppFeedback._();

  static void success(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.check_circle, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ]),
        backgroundColor: AppColors.accent,
      ));
  }

  static void error(BuildContext context, Object error) {
    final message = ApiException.from(error).displayMessage;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          const Icon(Icons.error_outline, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ]),
        backgroundColor: AppColors.danger,
        duration: const Duration(seconds: 5),
      ));
  }

  /// Demande confirmation avant une action sensible. Renvoie true si confirmé.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirmer',
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(
            style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// Demande un texte (motif d'annulation, mot de passe...). Renvoie null si annulé.
  static Future<String?> prompt(
    BuildContext context, {
    required String title,
    required String label,
    String confirmLabel = 'Valider',
    bool obscure = false,
    bool required = false,
    String? Function(String?)? validator,
  }) {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            obscureText: obscure,
            autofocus: true,
            decoration: InputDecoration(labelText: required ? '$label *' : label),
            validator: validator ??
                (required ? (v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire.' : null : null),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(context, controller.text.trim());
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }
}
