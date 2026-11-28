import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../appointments/data/appointment_repository.dart';
import '../../appointments/presentation/appointment_tile.dart';
import '../../auth/application/auth_controller.dart';
import '../../consultations/data/consultation_repository.dart';
import '../../invoices/data/invoice_repository.dart';
import '../../invoices/presentation/invoice_list_screen.dart';
import '../data/patient_models.dart';
import '../data/patient_repository.dart';

final _patientAppointmentsProvider = FutureProvider.autoDispose.family((ref, int patientId) async =>
    (await ref.watch(appointmentRepositoryProvider).search(patientId: patientId, size: 10, newestFirst: true)).content);

final _patientConsultationsProvider = FutureProvider.autoDispose.family((ref, int patientId) async =>
    (await ref.watch(consultationRepositoryProvider).search(patientId: patientId, size: 10)).content);

final _patientInvoicesProvider = FutureProvider.autoDispose.family((ref, int patientId) async =>
    (await ref.watch(invoiceRepositoryProvider).search(patientId: patientId, size: 10)).content);

class PatientDetailScreen extends ConsumerWidget {
  const PatientDetailScreen({super.key, required this.patientId});

  final int patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final provider = patientProvider(patientId);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiche patient'),
        actions: [
          if (user.isFrontDesk)
            IconButton(
              tooltip: 'Modifier',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await context.push('/patients/$patientId/edit');
                ref.invalidate(provider);
              },
            ),
        ],
      ),
      body: AsyncValueView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (p) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(provider);
            ref.invalidate(_patientAppointmentsProvider(patientId));
            ref.invalidate(_patientConsultationsProvider(patientId));
            ref.invalidate(_patientInvoicesProvider(patientId));
          },
          child: ListView(padding: const EdgeInsets.all(16), children: [
            _Header(patient: p),
            const SizedBox(height: 16),
            _Actions(patient: p),
            const SizedBox(height: 16),
            SectionCard(title: 'Informations', child: Column(children: [
              InfoRow(label: 'Date de naissance', value: '${Fmt.date(p.birthDate)} (${p.age} ans)', icon: Icons.cake_outlined),
              InfoRow(label: 'Sexe', value: p.gender.label, icon: Icons.wc),
              InfoRow(label: 'Téléphone', value: p.phone, icon: Icons.phone_outlined),
              InfoRow(label: 'Email', value: p.email, icon: Icons.email_outlined),
              InfoRow(label: 'Adresse', value: p.address, icon: Icons.home_outlined),
              InfoRow(label: 'Groupe sanguin', value: p.bloodGroup, icon: Icons.bloodtype_outlined),
              InfoRow(label: 'Contact urgence',
                  value: [p.emergencyContactName, p.emergencyContactPhone].whereType<String>().join(' • '),
                  icon: Icons.contact_emergency_outlined),
              InfoRow(label: 'Accès en ligne', value: p.hasAccount ? 'Oui' : 'Non', icon: Icons.phone_android),
            ])),
            const SizedBox(height: 16),
            _Section(
              title: 'Rendez-vous récents',
              value: ref.watch(_patientAppointmentsProvider(patientId)),
              empty: 'Aucun rendez-vous.',
              builder: (list) => [for (final a in list) AppointmentTile(appointment: a, showPatient: false, showDate: true)],
            ),
            if (user.isDoctor) ...[
              const SizedBox(height: 16),
              _Section(
                title: 'Historique des consultations',
                value: ref.watch(_patientConsultationsProvider(patientId)),
                empty: 'Aucune consultation.',
                builder: (list) => [
                  for (final c in list)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.assignment_outlined, color: AppColors.primary),
                        title: Text(c.diagnosis ?? c.reason),
                        subtitle: Text('${Fmt.date(c.consultationDate)} • ${c.doctorName}'),
                        trailing: StatusChip(label: c.status.label, color: c.isCompleted ? AppColors.accent : AppColors.warning),
                        onTap: () => context.push('/consultations/${c.id}'),
                      ),
                    ),
                ],
              ),
            ],
            if (user.isFrontDesk) ...[
              const SizedBox(height: 16),
              _Section(
                title: 'Factures',
                value: ref.watch(_patientInvoicesProvider(patientId)),
                empty: 'Aucune facture.',
                builder: (list) => [for (final i in list) InvoiceCard(invoice: i)],
              ),
            ],
            const SizedBox(height: 32),
          ]),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.patient});

  final Patient patient;

  @override
  Widget build(BuildContext context) => SectionCard(
        child: Row(children: [
          InitialsAvatar(initials: Fmt.initials(patient.fullName), radius: 30),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(patient.fullName, style: Theme.of(context).textTheme.titleLarge),
              Text('Dossier n° ${patient.id}', style: const TextStyle(color: AppColors.textSecondary)),
              if (patient.archived) ...[
                const SizedBox(height: 6),
                const StatusChip(label: 'Dossier archivé', color: AppColors.neutral),
              ],
            ]),
          ),
        ]),
      );
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.patient});

  final Patient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final repo = ref.read(patientRepositoryProvider);
    final actions = <Widget>[
      if (user.isFrontDesk && !patient.archived)
        _ActionButton(icon: Icons.event, label: 'Rendez-vous',
            onTap: () => context.push('/appointments/new?patientId=${patient.id}')),
      if (user.isDoctor) ...[
        _ActionButton(icon: Icons.folder_shared_outlined, label: 'Dossier médical',
            onTap: () => context.push('/patients/${patient.id}/record')),
        if (!patient.archived)
          _ActionButton(icon: Icons.add_circle_outline, label: 'Consultation',
              onTap: () => context.push('/consultations/new?patientId=${patient.id}')),
      ],
      if (user.isFrontDesk && !patient.archived)
        _ActionButton(icon: Icons.receipt_long_outlined, label: 'Facturer',
            onTap: () => context.push('/invoices/new?patientId=${patient.id}')),
      if (user.isFrontDesk && !patient.hasAccount && !patient.archived)
        _ActionButton(
          icon: Icons.phone_android,
          label: 'Accès en ligne',
          onTap: () async {
            if (patient.email == null) {
              AppFeedback.error(context, 'Renseignez d\'abord l\'email du patient (bouton Modifier).');
              return;
            }
            final password = await AppFeedback.prompt(context,
                title: 'Créer l\'accès en ligne',
                label: 'Mot de passe initial',
                obscure: true,
                confirmLabel: 'Créer',
                validator: Validators.password);
            if (password == null || !context.mounted) return;
            try {
              await repo.createAccount(patient.id, password);
              ref.invalidate(patientProvider(patient.id));
              if (context.mounted) {
                AppFeedback.success(context, 'Accès créé. Identifiant : ${patient.email}');
              }
            } catch (e) {
              if (context.mounted) AppFeedback.error(context, e);
            }
          },
        ),
      if (user.isFrontDesk)
        _ActionButton(
          icon: patient.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
          label: patient.archived ? 'Désarchiver' : 'Archiver',
          color: patient.archived ? AppColors.accent : AppColors.neutral,
          onTap: () async {
            final ok = await AppFeedback.confirm(context,
                title: patient.archived ? 'Désarchiver le dossier ?' : 'Archiver le dossier ?',
                message: patient.archived
                    ? 'Le patient pourra de nouveau prendre rendez-vous.'
                    : 'Le dossier et tout l\'historique médical sont conservés, mais le patient ne pourra plus '
                        'prendre de rendez-vous et son accès en ligne sera désactivé.',
                confirmLabel: patient.archived ? 'Désarchiver' : 'Archiver',
                destructive: !patient.archived);
            if (!ok) return;
            try {
              await repo.setArchived(patient.id, !patient.archived);
              ref.invalidate(patientProvider(patient.id));
              if (context.mounted) AppFeedback.success(context, patient.archived ? 'Dossier désarchivé.' : 'Dossier archivé.');
            } catch (e) {
              if (context.mounted) AppFeedback.error(context, e);
            }
          },
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 10, runSpacing: 10, children: actions);
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap, this.color = AppColors.primary});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => ActionChip(
        avatar: Icon(icon, color: color, size: 18),
        label: Text(label),
        onPressed: onTap,
      );
}

class _Section<T> extends StatelessWidget {
  const _Section({required this.title, required this.value, required this.empty, required this.builder});

  final String title;
  final AsyncValue<List<T>> value;
  final String empty;
  final List<Widget> Function(List<T>) builder;

  @override
  Widget build(BuildContext context) => SectionCard(
        title: title,
        child: value.when(
          loading: () => const Padding(padding: EdgeInsets.all(16), child: LoadingView()),
          error: (e, _) => ErrorView(error: e),
          data: (list) => list.isEmpty
              ? Padding(padding: const EdgeInsets.all(8), child: Text(empty, style: const TextStyle(color: AppColors.textSecondary)))
              : Column(children: [
                  for (final w in builder(list)) Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
                ]),
        ),
      );
}
