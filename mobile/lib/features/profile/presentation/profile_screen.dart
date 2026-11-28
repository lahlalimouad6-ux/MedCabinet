import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mon profil')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(
          child: Column(children: [
            InitialsAvatar(initials: Fmt.initials('${user.firstName} ${user.lastName}'), radius: 36),
            const SizedBox(height: 12),
            Text(user.fullName, style: Theme.of(context).textTheme.titleLarge),
            Text(user.email, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            StatusChip(label: user.role.label, color: AppColors.primary),
            if (user.lastLoginAt != null) ...[
              const SizedBox(height: 8),
              Text('Dernière connexion : ${Fmt.dateTime(user.lastLoginAt)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ]),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Modifier mes informations'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _EditProfileScreen())),
            ),
            if (user.isPatient && user.patientId != null)
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Ma fiche patient'),
                subtitle: const Text('Adresse, groupe sanguin, contact d\'urgence'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/patients/${user.patientId}/edit'),
              ),
            if (user.isDoctor && user.doctorId != null)
              ListTile(
                leading: const Icon(Icons.edit_calendar_outlined),
                title: const Text('Mes horaires et indisponibilités'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/doctors/${user.doctorId}'),
              ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Changer mon mot de passe'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _ChangePasswordScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Notifications'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/notifications'),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Paramètres'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/settings'),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
          onPressed: () async {
            final ok = await AppFeedback.confirm(context,
                title: 'Se déconnecter ?', message: 'Votre session sera fermée sur cet appareil.', confirmLabel: 'Déconnexion',
                destructive: true);
            if (ok) await ref.read(authControllerProvider.notifier).logout();
          },
          icon: const Icon(Icons.logout),
          label: const Text('Se déconnecter'),
        ),
      ]),
    );
  }
}

class _EditProfileScreen extends ConsumerStatefulWidget {
  const _EditProfileScreen();

  @override
  ConsumerState<_EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<_EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _user = ref.read(currentUserProvider);
  late final _firstName = TextEditingController(text: _user.firstName);
  late final _lastName = TextEditingController(text: _user.lastName);
  late final _phone = TextEditingController(text: _user.phone);
  bool _saving = false;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).updateProfile(
          firstName: _firstName.text.trim(), lastName: _lastName.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim());
      await ref.read(authControllerProvider.notifier).refreshProfile();
      if (!mounted) return;
      AppFeedback.success(context, 'Profil mis à jour.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mes informations')),
        body: Form(
          key: _formKey,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            AppTextField(controller: _firstName, label: 'Prénom', required: true, icon: Icons.person_outline,
                validator: (v) => Validators.required(v, 'Le prénom')),
            formGap,
            AppTextField(controller: _lastName, label: 'Nom', required: true, icon: Icons.badge_outlined,
                validator: (v) => Validators.required(v, 'Le nom')),
            formGap,
            AppTextField(controller: _phone, label: 'Téléphone', icon: Icons.phone_outlined, keyboardType: TextInputType.phone,
                validator: (v) => Validators.phone(v, optional: true)),
            const RequiredFieldsNote(),
            LoadingButton(label: 'Enregistrer', loading: _saving, onPressed: _save, icon: Icons.save_outlined),
          ]),
        ),
      );
}

class _ChangePasswordScreen extends ConsumerStatefulWidget {
  const _ChangePasswordScreen();

  @override
  ConsumerState<_ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<_ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(_current.text, _password.text);
      if (!mounted) return;
      AppFeedback.success(context, 'Mot de passe modifié. Veuillez vous reconnecter.');
      // Le backend révoque toutes les sessions : on se déconnecte localement.
      await ref.read(authControllerProvider.notifier).logout();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mot de passe')),
        body: Form(
          key: _formKey,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            AppTextField(controller: _current, label: 'Mot de passe actuel', required: true, obscure: true, icon: Icons.lock_outline,
                validator: (v) => Validators.required(v, 'Le mot de passe actuel')),
            formGap,
            AppTextField(controller: _password, label: 'Nouveau mot de passe', required: true, obscure: true,
                icon: Icons.lock_reset, validator: Validators.password),
            formGap,
            AppTextField(controller: _confirm, label: 'Confirmer', required: true, obscure: true, icon: Icons.lock_reset,
                validator: Validators.confirm(() => _password.text)),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Par sécurité, toutes vos sessions seront fermées.', style: TextStyle(color: AppColors.textSecondary)),
            ),
            LoadingButton(label: 'Changer le mot de passe', loading: _saving, onPressed: _save, icon: Icons.check),
          ]),
        ),
      );
}
