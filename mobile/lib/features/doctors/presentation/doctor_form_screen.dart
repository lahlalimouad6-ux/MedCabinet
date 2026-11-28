import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../data/doctor_models.dart';
import '../data/doctor_repository.dart';

/// Création (avec son compte de connexion) ou modification d'un médecin. Réservé à l'ADMIN.
class DoctorFormScreen extends ConsumerWidget {
  const DoctorFormScreen({super.key, this.doctorId});

  final int? doctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (doctorId == null) return const _DoctorForm();
    final provider = doctorProvider(doctorId!);
    return ref.watch(provider).when(
          data: (d) => _DoctorForm(existing: d),
          loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
        );
  }
}

class _DoctorForm extends ConsumerStatefulWidget {
  const _DoctorForm({this.existing});

  final Doctor? existing;

  @override
  ConsumerState<_DoctorForm> createState() => _DoctorFormState();
}

class _DoctorFormState extends ConsumerState<_DoctorForm> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.existing?.firstName);
  late final _lastName = TextEditingController(text: widget.existing?.lastName);
  late final _email = TextEditingController(text: widget.existing?.email);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _password = TextEditingController();
  late final _specialty = TextEditingController(text: widget.existing?.specialty);
  late final _license = TextEditingController(text: widget.existing?.licenseNumber);
  late final _duration = TextEditingController(text: '${widget.existing?.consultationDurationMin ?? 30}');
  late final _fee = TextEditingController(text: widget.existing?.consultationFee.toStringAsFixed(2) ?? '250.00');
  late bool _active = widget.existing?.active ?? true;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _email, _phone, _password, _specialty, _license, _duration, _fee]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isEdit && !_active && widget.existing!.active) {
      final ok = await AppFeedback.confirm(context,
          title: 'Désactiver ce médecin ?',
          message: 'Il n\'apparaîtra plus dans la prise de rendez-vous. Ses consultations sont conservées.',
          confirmLabel: 'Désactiver',
          destructive: true);
      if (!ok) return;
    }
    setState(() => _saving = true);
    final input = DoctorInput(
      email: _email.text.trim(),
      password: _isEdit ? null : _password.text,
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      phone: _phone.text.trim(),
      specialty: _specialty.text.trim(),
      licenseNumber: _license.text.trim(),
      consultationDurationMin: int.parse(_duration.text.trim()),
      consultationFee: Validators.parseAmount(_fee.text)!,
      active: _active,
    );
    try {
      final repo = ref.read(doctorRepositoryProvider);
      final saved = _isEdit ? await repo.update(widget.existing!.id, input) : await repo.create(input);
      ref.invalidate(doctorProvider(saved.id));
      ref.invalidate(activeDoctorsProvider);
      if (!mounted) return;
      AppFeedback.success(context, _isEdit ? 'Médecin mis à jour.' : 'Médecin créé. Définissez maintenant ses horaires.');
      if (_isEdit) {
        context.pop();
      } else {
        context.pushReplacement('/doctors/${saved.id}/schedule');
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_isEdit ? 'Modifier le médecin' : 'Nouveau médecin')),
        body: Form(
          key: _formKey,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            AppTextField(controller: _lastName, label: 'Nom', required: true, icon: Icons.badge_outlined,
                validator: (v) => Validators.required(v, 'Le nom')),
            formGap,
            AppTextField(controller: _firstName, label: 'Prénom', required: true, icon: Icons.person_outline,
                validator: (v) => Validators.required(v, 'Le prénom')),
            formGap,
            AppTextField(controller: _email, label: 'Email (identifiant de connexion)', required: true,
                icon: Icons.email_outlined, keyboardType: TextInputType.emailAddress, validator: (v) => Validators.email(v)),
            formGap,
            if (!_isEdit) ...[
              AppTextField(controller: _password, label: 'Mot de passe initial', required: true, icon: Icons.lock_outline,
                  obscure: true, validator: Validators.password),
              formGap,
            ],
            AppTextField(controller: _phone, label: 'Téléphone', required: true, icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone, validator: (v) => Validators.phone(v)),
            formGap,
            AppTextField(controller: _specialty, label: 'Spécialité', required: true, icon: Icons.medical_services_outlined,
                validator: (v) => Validators.required(v, 'La spécialité')),
            formGap,
            AppTextField(controller: _license, label: 'Numéro professionnel', required: true, icon: Icons.verified_outlined,
                validator: (v) => Validators.required(v, 'Le numéro professionnel')),
            formGap,
            Row(children: [
              Expanded(
                child: AppTextField(
                  controller: _duration,
                  label: 'Durée (min)',
                  required: true,
                  icon: Icons.timer_outlined,
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    return n == null || n < 5 || n > 240 ? 'Entre 5 et 240.' : null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(controller: _fee, label: 'Tarif (DH)', required: true, icon: Icons.payments_outlined,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true), validator: (v) => Validators.amount(v)),
              ),
            ]),
            if (_isEdit) ...[
              formGap,
              SwitchListTile(
                value: _active,
                onChanged: (v) => setState(() => _active = v),
                title: const Text('Médecin actif'),
                subtitle: const Text('Visible pour la prise de rendez-vous'),
              ),
            ],
            const RequiredFieldsNote(),
            const SizedBox(height: 8),
            LoadingButton(label: _isEdit ? 'Enregistrer' : 'Créer le médecin', loading: _saving, onPressed: _save,
                icon: Icons.save_outlined),
          ]),
        ),
      );
}
