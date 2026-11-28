import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../../dashboard/data/dashboard_repository.dart';

/// Paramètres : paramètres du cabinet (modifiables par l'ADMIN) et informations sur l'application.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AsyncValueView(
          value: ref.watch(clinicSettingsProvider),
          onRetry: () => ref.invalidate(clinicSettingsProvider),
          data: (s) => user.isAdmin ? _ClinicSettingsForm(settings: s) : _ClinicSettingsView(settings: s),
        ),
        const SizedBox(height: 16),
        SectionCard(title: 'Application', child: Column(children: [
          const InfoRow(label: 'Version', value: '1.0.0', icon: Icons.info_outline),
          const InfoRow(label: 'Serveur API', value: Env.apiBaseUrl, icon: Icons.dns_outlined),
          InfoRow(label: 'Mode', value: kDebugMode ? 'Développement (démonstration)' : 'Production', icon: Icons.build_outlined),
          const InfoRow(label: 'Notifications push', value: 'Non configurées (notifications internes actives)',
              icon: Icons.notifications_off_outlined),
        ])),
        const SizedBox(height: 16),
        const SectionCard(
          title: 'Confidentialité',
          child: Text(
            'Les données médicales sont accessibles uniquement au médecin traitant et au patient. '
            'Les accès et modifications sensibles sont journalisés. Les jetons de session sont stockés '
            'de manière chiffrée sur l\'appareil. Les ordonnances générées le sont à titre de démonstration : '
            'leur validité juridique nécessite la conformité aux exigences réglementaires applicables.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ]),
    );
  }
}

class _ClinicSettingsView extends StatelessWidget {
  const _ClinicSettingsView({required this.settings});

  final ClinicSettings settings;

  @override
  Widget build(BuildContext context) => SectionCard(title: 'Cabinet', child: Column(children: [
        InfoRow(label: 'Nom', value: settings.clinicName, icon: Icons.local_hospital_outlined),
        InfoRow(label: 'Adresse', value: settings.address, icon: Icons.place_outlined),
        InfoRow(label: 'Téléphone', value: settings.phone, icon: Icons.phone_outlined),
        InfoRow(label: 'Email', value: settings.email, icon: Icons.email_outlined),
        InfoRow(label: 'Annulation en ligne', value: 'Jusqu\'à ${settings.patientCancelMinHours} h avant', icon: Icons.event_busy),
        InfoRow(label: 'Tarif par défaut', value: Fmt.money(settings.defaultConsultationFee), icon: Icons.payments_outlined),
      ]));
}

class _ClinicSettingsForm extends ConsumerStatefulWidget {
  const _ClinicSettingsForm({required this.settings});

  final ClinicSettings settings;

  @override
  ConsumerState<_ClinicSettingsForm> createState() => _ClinicSettingsFormState();
}

class _ClinicSettingsFormState extends ConsumerState<_ClinicSettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.settings.clinicName);
  late final _address = TextEditingController(text: widget.settings.address);
  late final _phone = TextEditingController(text: widget.settings.phone);
  late final _email = TextEditingController(text: widget.settings.email);
  late final _hours = TextEditingController(text: '${widget.settings.patientCancelMinHours}');
  late final _fee = TextEditingController(text: widget.settings.defaultConsultationFee.toStringAsFixed(2));
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _address, _phone, _email, _hours, _fee]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(dashboardRepositoryProvider).updateSettings(ClinicSettings(
            clinicName: _name.text.trim(),
            address: _opt(_address),
            phone: _opt(_phone),
            email: _opt(_email),
            patientCancelMinHours: int.parse(_hours.text.trim()),
            defaultConsultationFee: Validators.parseAmount(_fee.text)!,
          ));
      ref.invalidate(clinicSettingsProvider);
      if (mounted) AppFeedback.success(context, 'Paramètres du cabinet enregistrés.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Paramètres du cabinet',
        child: Form(
          key: _formKey,
          child: Column(children: [
            AppTextField(controller: _name, label: 'Nom du cabinet', required: true, icon: Icons.local_hospital_outlined,
                validator: (v) => Validators.required(v, 'Le nom')),
            formGap,
            AppTextField(controller: _address, label: 'Adresse', icon: Icons.place_outlined, validator: Validators.maxLength(255)),
            formGap,
            AppTextField(controller: _phone, label: 'Téléphone', icon: Icons.phone_outlined, keyboardType: TextInputType.phone,
                validator: (v) => Validators.phone(v, optional: true)),
            formGap,
            AppTextField(controller: _email, label: 'Email', icon: Icons.email_outlined, keyboardType: TextInputType.emailAddress,
                validator: (v) => Validators.email(v, optional: true)),
            formGap,
            AppTextField(
              controller: _hours,
              label: 'Délai minimal d\'annulation patient (heures)',
              required: true,
              icon: Icons.event_busy,
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                return n == null || n < 0 || n > 168 ? 'Entre 0 et 168 heures.' : null;
              },
            ),
            formGap,
            AppTextField(controller: _fee, label: 'Tarif de consultation par défaut (DH)', required: true,
                icon: Icons.payments_outlined, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) => Validators.amount(v)),
            const RequiredFieldsNote(),
            LoadingButton(label: 'Enregistrer', loading: _saving, onPressed: _save, icon: Icons.save_outlined),
          ]),
        ),
      );
}
