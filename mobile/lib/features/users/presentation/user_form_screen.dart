import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../../auth/data/auth_models.dart';
import '../data/user_models.dart';
import '../data/user_repository.dart';

/// Création (ADMIN / SECRETARY) ou modification d'un compte.
class UserFormScreen extends ConsumerWidget {
  const UserFormScreen({super.key, this.userId});

  final int? userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (userId == null) return const _UserForm();
    final provider = userProvider(userId!);
    return ref.watch(provider).when(
          data: (u) => _UserForm(existing: u),
          loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
        );
  }
}

class _UserForm extends ConsumerStatefulWidget {
  const _UserForm({this.existing});

  final AppUser? existing;

  @override
  ConsumerState<_UserForm> createState() => _UserFormState();
}

class _UserFormState extends ConsumerState<_UserForm> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.existing?.firstName);
  late final _lastName = TextEditingController(text: widget.existing?.lastName);
  late final _email = TextEditingController(text: widget.existing?.email);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  final _password = TextEditingController();
  Role _role = Role.secretary;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(userRepositoryProvider);
    final phone = _phone.text.trim().isEmpty ? null : _phone.text.trim();
    try {
      if (_isEdit) {
        await repo.update(widget.existing!.id,
            email: _email.text.trim(), firstName: _firstName.text.trim(), lastName: _lastName.text.trim(), phone: phone,
            newPassword: _password.text.isEmpty ? null : _password.text);
        ref.invalidate(userProvider(widget.existing!.id));
      } else {
        await repo.create(email: _email.text.trim(), password: _password.text, role: _role,
            firstName: _firstName.text.trim(), lastName: _lastName.text.trim(), phone: phone);
      }
      if (!mounted) return;
      AppFeedback.success(context, _isEdit ? 'Compte mis à jour.' : 'Compte créé.');
      context.pop();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_isEdit ? 'Modifier le compte' : 'Nouveau compte')),
        body: Form(
          key: _formKey,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (!_isEdit) ...[
              SegmentedButton<Role>(
                segments: const [
                  ButtonSegment(value: Role.secretary, label: Text('Secrétaire'), icon: Icon(Icons.support_agent)),
                  ButtonSegment(value: Role.admin, label: Text('Administrateur'), icon: Icon(Icons.admin_panel_settings_outlined)),
                ],
                selected: {_role},
                onSelectionChanged: (s) => setState(() => _role = s.first),
              ),
              formGap,
            ],
            AppTextField(controller: _lastName, label: 'Nom', required: true, icon: Icons.badge_outlined,
                validator: (v) => Validators.required(v, 'Le nom')),
            formGap,
            AppTextField(controller: _firstName, label: 'Prénom', required: true, icon: Icons.person_outline,
                validator: (v) => Validators.required(v, 'Le prénom')),
            formGap,
            AppTextField(controller: _email, label: 'Email (identifiant)', required: true, icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress, validator: (v) => Validators.email(v)),
            formGap,
            AppTextField(controller: _phone, label: 'Téléphone', icon: Icons.phone_outlined, keyboardType: TextInputType.phone,
                validator: (v) => Validators.phone(v, optional: true)),
            formGap,
            AppTextField(
              controller: _password,
              label: _isEdit ? 'Nouveau mot de passe (laisser vide pour ne pas changer)' : 'Mot de passe initial',
              required: !_isEdit,
              obscure: true,
              icon: Icons.lock_outline,
              validator: (v) => _isEdit && (v == null || v.isEmpty) ? null : Validators.password(v),
            ),
            const RequiredFieldsNote(),
            LoadingButton(label: _isEdit ? 'Enregistrer' : 'Créer le compte', loading: _saving, onPressed: _save,
                icon: Icons.save_outlined),
          ]),
        ),
      );
}
