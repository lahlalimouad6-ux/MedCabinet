import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../patients/data/patient_models.dart';
import '../application/auth_controller.dart';
import '../data/auth_models.dart';

/// Inscription d'un patient (crée le compte et le dossier, puis connecte automatiquement).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  DateTime? _birthDate;
  Gender _gender = Gender.female;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref.read(authControllerProvider.notifier).register(RegisterData(
            firstName: _firstName.text.trim(),
            lastName: _lastName.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
            phone: _phone.text.trim(),
            birthDate: _birthDate!,
            gender: _gender.api,
          ));
      if (mounted) AppFeedback.success(context, 'Bienvenue ! Votre compte patient est créé.');
    } on ApiException catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Créer un compte patient')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              AppTextField(controller: _firstName, label: 'Prénom', required: true, icon: Icons.person_outline,
                  validator: (v) => Validators.required(v, 'Le prénom')),
              formGap,
              AppTextField(controller: _lastName, label: 'Nom', required: true, icon: Icons.badge_outlined,
                  validator: (v) => Validators.required(v, 'Le nom')),
              formGap,
              DateField(
                label: 'Date de naissance',
                required: true,
                value: _birthDate,
                lastDate: DateTime.now().subtract(const Duration(days: 1)),
                onChanged: (d) => setState(() => _birthDate = d),
                icon: Icons.cake_outlined,
              ),
              formGap,
              SegmentedButton<Gender>(
                segments: [for (final g in Gender.values) ButtonSegment(value: g, label: Text(g.label))],
                selected: {_gender},
                onSelectionChanged: (s) => setState(() => _gender = s.first),
              ),
              formGap,
              AppTextField(controller: _phone, label: 'Téléphone', required: true, icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone, validator: (v) => Validators.phone(v)),
              formGap,
              AppTextField(controller: _email, label: 'Email', required: true, icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress, validator: (v) => Validators.email(v)),
              formGap,
              AppTextField(controller: _password, label: 'Mot de passe', required: true, icon: Icons.lock_outline,
                  obscure: true, validator: Validators.password,
                  hint: '8 caractères min., lettres et chiffres'),
              formGap,
              AppTextField(controller: _confirm, label: 'Confirmer le mot de passe', required: true,
                  icon: Icons.lock_outline, obscure: true, validator: Validators.confirm(() => _password.text)),
              const RequiredFieldsNote(),
              const SizedBox(height: 8),
              LoadingButton(label: 'Créer mon compte', loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}
