import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../data/patient_models.dart';
import '../data/patient_repository.dart';

/// Création ou modification d'une fiche patient.
class PatientFormScreen extends ConsumerWidget {
  const PatientFormScreen({super.key, this.patientId});

  final int? patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (patientId == null) return const _PatientForm();
    final provider = patientProvider(patientId!);
    return ref.watch(provider).when(
          data: (p) => _PatientForm(existing: p),
          loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
        );
  }
}

class _PatientForm extends ConsumerStatefulWidget {
  const _PatientForm({this.existing});

  final Patient? existing;

  @override
  ConsumerState<_PatientForm> createState() => _PatientFormState();
}

class _PatientFormState extends ConsumerState<_PatientForm> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.existing?.firstName);
  late final _lastName = TextEditingController(text: widget.existing?.lastName);
  late final _phone = TextEditingController(text: widget.existing?.phone);
  late final _email = TextEditingController(text: widget.existing?.email);
  late final _address = TextEditingController(text: widget.existing?.address);
  late final _contactName = TextEditingController(text: widget.existing?.emergencyContactName);
  late final _contactPhone = TextEditingController(text: widget.existing?.emergencyContactPhone);
  late DateTime? _birthDate = widget.existing?.birthDate;
  late Gender _gender = widget.existing?.gender ?? Gender.female;
  late String? _bloodGroup = widget.existing?.bloodGroup;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _phone, _email, _address, _contactName, _contactPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final input = PatientInput(
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      birthDate: _birthDate!,
      gender: _gender,
      phone: _phone.text.trim(),
      email: _opt(_email),
      address: _opt(_address),
      bloodGroup: _bloodGroup,
      emergencyContactName: _opt(_contactName),
      emergencyContactPhone: _opt(_contactPhone),
    );
    try {
      final repo = ref.read(patientRepositoryProvider);
      final saved = _isEdit ? await repo.update(widget.existing!.id, input) : await repo.create(input);
      ref.invalidate(patientProvider(saved.id));
      if (!mounted) return;
      AppFeedback.success(context, _isEdit ? 'Fiche patient mise à jour.' : 'Patient enregistré.');
      if (_isEdit) {
        context.pop();
      } else {
        context.pushReplacement('/patients/${saved.id}');
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_isEdit ? 'Modifier le patient' : 'Nouveau patient')),
        body: Form(
          key: _formKey,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Identité', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            AppTextField(controller: _lastName, label: 'Nom', required: true, icon: Icons.badge_outlined,
                validator: Validators.all([(v) => Validators.required(v, 'Le nom'), Validators.maxLength(80)])),
            formGap,
            AppTextField(controller: _firstName, label: 'Prénom', required: true, icon: Icons.person_outline,
                validator: Validators.all([(v) => Validators.required(v, 'Le prénom'), Validators.maxLength(80)])),
            formGap,
            DateField(label: 'Date de naissance', required: true, value: _birthDate, icon: Icons.cake_outlined,
                lastDate: DateTime.now().subtract(const Duration(days: 1)),
                onChanged: (d) => setState(() => _birthDate = d)),
            formGap,
            SegmentedButton<Gender>(
              segments: [for (final g in Gender.values) ButtonSegment(value: g, label: Text(g.label))],
              selected: {_gender},
              onSelectionChanged: (s) => setState(() => _gender = s.first),
            ),
            formGap,
            DropdownButtonFormField<String?>(
              initialValue: _bloodGroup,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Groupe sanguin', prefixIcon: Icon(Icons.bloodtype_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('Non renseigné')),
                for (final g in bloodGroups) DropdownMenuItem(value: g, child: Text(g)),
              ],
              onChanged: (v) => setState(() => _bloodGroup = v),
            ),
            const SizedBox(height: 24),
            Text('Coordonnées', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            AppTextField(controller: _phone, label: 'Téléphone', required: true, icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone, validator: (v) => Validators.phone(v)),
            formGap,
            AppTextField(controller: _email, label: 'Email', icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress, validator: (v) => Validators.email(v, optional: true),
                hint: 'Nécessaire pour créer un accès en ligne'),
            formGap,
            AppTextField(controller: _address, label: 'Adresse', icon: Icons.home_outlined, maxLines: 2,
                validator: Validators.maxLength(255)),
            const SizedBox(height: 24),
            Text('Contact d\'urgence', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            AppTextField(controller: _contactName, label: 'Nom du contact', icon: Icons.contact_emergency_outlined,
                validator: Validators.maxLength(120)),
            formGap,
            AppTextField(controller: _contactPhone, label: 'Téléphone du contact', icon: Icons.phone_in_talk_outlined,
                keyboardType: TextInputType.phone, validator: (v) => Validators.phone(v, optional: true)),
            const RequiredFieldsNote(),
            const SizedBox(height: 8),
            LoadingButton(label: _isEdit ? 'Enregistrer les modifications' : 'Créer le patient', loading: _saving,
                onPressed: _save, icon: Icons.save_outlined),
            const SizedBox(height: 24),
          ]),
        ),
      );
}
