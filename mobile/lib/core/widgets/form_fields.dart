import 'package:material_ui/material_ui.dart';

import '../utils/formatters.dart';

/// Champ texte standard. Les champs obligatoires sont marqués d'un astérisque.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.required = false,
    this.validator,
    this.keyboardType,
    this.obscure = false,
    this.maxLines = 1,
    this.icon,
    this.hint,
    this.enabled = true,
    this.textInputAction,
    this.suffix,
    this.onSubmitted,
    this.autofillHints,
  });

  final TextEditingController controller;
  final String label;
  final bool required;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscure;
  final int maxLines;
  final IconData? icon;
  final String? hint;
  final bool enabled;
  final TextInputAction? textInputAction;
  final Widget? suffix;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        enabled: enabled,
        obscureText: obscure,
        keyboardType: keyboardType ?? (maxLines > 1 ? TextInputType.multiline : null),
        maxLines: obscure ? 1 : maxLines,
        minLines: maxLines > 1 ? 2 : null,
        textInputAction: textInputAction ?? (maxLines > 1 ? TextInputAction.newline : TextInputAction.next),
        onFieldSubmitted: onSubmitted,
        autofillHints: autofillHints,
        validator: validator,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
          suffixIcon: suffix,
          alignLabelWithHint: maxLines > 1,
        ),
      );
}

/// Champ de date (sélecteur Material en français).
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.required = false,
    this.firstDate,
    this.lastDate,
    this.icon = Icons.calendar_today_outlined,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final bool required;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final IconData icon;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
        initialValue: value,
        validator: (_) => required && value == null ? '$label est obligatoire.' : null,
        builder: (field) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? (lastDate != null && lastDate!.isBefore(now) ? lastDate! : now),
              firstDate: firstDate ?? DateTime(1900),
              lastDate: lastDate ?? DateTime(now.year + 2),
            );
            if (picked != null) {
              onChanged(picked);
              field.didChange(picked);
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: required ? '$label *' : label,
              prefixIcon: Icon(icon),
              errorText: field.errorText,
            ),
            child: Text(value == null ? 'Choisir une date' : Fmt.date(value)),
          ),
        ),
      );
}

/// Espacement vertical standard entre champs.
const formGap = SizedBox(height: 14);

/// Bouton principal avec indicateur de chargement.
class LoadingButton extends StatelessWidget {
  const LoadingButton({super.key, required this.label, required this.loading, required this.onPressed, this.icon});

  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1)),
              ]),
      );
}

/// Mention des champs obligatoires, affichée en bas des formulaires.
class RequiredFieldsNote extends StatelessWidget {
  const RequiredFieldsNote({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(top: 4, bottom: 8),
        child: Text('* Champs obligatoires', style: TextStyle(fontSize: 12, color: Colors.black54)),
      );
}
