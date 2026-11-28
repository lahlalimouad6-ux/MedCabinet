import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../../appointments/data/appointment_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../patients/data/patient_repository.dart';
import '../../prescriptions/data/prescription_repository.dart';
import '../data/consultation_models.dart';
import '../data/consultation_repository.dart';

/// Consultation médicale.
/// - Nouvelle consultation : depuis un rendez-vous (`appointmentId`) ou en urgence (`patientId`).
/// - Consultation existante : modifiable par son auteur, en lecture seule pour les autres.
class ConsultationScreen extends ConsumerWidget {
  const ConsultationScreen({super.key, this.consultationId, this.appointmentId, this.patientId});

  final int? consultationId;
  final int? appointmentId;
  final int? patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (consultationId == null) return _ConsultationEditor(appointmentId: appointmentId, patientId: patientId);
    final provider = consultationProvider(consultationId!);
    final user = ref.watch(currentUserProvider);
    return ref.watch(provider).when(
          loading: () => Scaffold(appBar: AppBar(title: const Text('Consultation')), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(title: const Text('Consultation')),
              body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
          data: (c) => user.isDoctor && user.doctorId == c.doctorId
              ? _ConsultationEditor(existing: c)
              : _ConsultationView(consultation: c),
        );
  }
}

class _ConsultationEditor extends ConsumerStatefulWidget {
  const _ConsultationEditor({this.existing, this.appointmentId, this.patientId});

  final Consultation? existing;
  final int? appointmentId;
  final int? patientId;

  @override
  ConsumerState<_ConsultationEditor> createState() => _ConsultationEditorState();
}

class _ConsultationEditorState extends ConsumerState<_ConsultationEditor> {
  final _formKey = GlobalKey<FormState>();
  late Consultation? _current = widget.existing;
  late final _reason = TextEditingController(text: widget.existing?.reason);
  late final _symptoms = TextEditingController(text: widget.existing?.symptoms);
  late final _diagnosis = TextEditingController(text: widget.existing?.diagnosis);
  late final _observations = TextEditingController(text: widget.existing?.observations);
  late final _treatment = TextEditingController(text: widget.existing?.recommendedTreatment);
  late final _notes = TextEditingController(text: widget.existing?.privateNotes);
  String? _patientName;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _patientName = widget.existing?.patientName;
    if (widget.appointmentId != null) {
      ref.read(appointmentRepositoryProvider).get(widget.appointmentId!).then((a) {
        if (!mounted) return;
        setState(() => _patientName = a.patientName);
        if (_reason.text.isEmpty) _reason.text = a.reason;
      }, onError: (_) {});
    } else if (widget.patientId != null) {
      ref.read(patientRepositoryProvider).get(widget.patientId!).then((p) {
        if (mounted) setState(() => _patientName = p.fullName);
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    for (final c in [_reason, _symptoms, _diagnosis, _observations, _treatment, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  ConsultationInput get _input => ConsultationInput(
        reason: _reason.text.trim(),
        symptoms: _opt(_symptoms),
        diagnosis: _opt(_diagnosis),
        observations: _opt(_observations),
        recommendedTreatment: _opt(_treatment),
        privateNotes: _opt(_notes),
      );

  /// Enregistre ; renvoie la consultation sauvegardée, ou null en cas d'erreur.
  Future<Consultation?> _save({bool showSuccess = true}) async {
    if (!_formKey.currentState!.validate()) return null;
    if (_current?.isCompleted == true) {
      final ok = await AppFeedback.confirm(context,
          title: 'Amender une consultation clôturée ?',
          message: 'La modification sera tracée dans le journal d\'audit (champs modifiés, auteur, date).',
          confirmLabel: 'Amender');
      if (!ok) return null;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(consultationRepositoryProvider);
      final saved = _current == null
          ? await repo.create(_input, appointmentId: widget.appointmentId, patientId: widget.patientId)
          : await repo.update(_current!.id, _input);
      ref.invalidate(consultationProvider(saved.id));
      setState(() => _current = saved);
      if (widget.appointmentId != null) ref.invalidate(appointmentProvider(widget.appointmentId!));
      if (mounted && showSuccess) AppFeedback.success(context, 'Consultation enregistrée.');
      return saved;
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _complete() async {
    if (_diagnosis.text.trim().isEmpty) {
      AppFeedback.error(context, 'Renseignez le diagnostic avant de clôturer.');
      return;
    }
    final ok = await AppFeedback.confirm(context,
        title: 'Clôturer la consultation ?',
        message: 'Le patient pourra consulter le diagnostic et le traitement. Le rendez-vous associé sera marqué terminé.',
        confirmLabel: 'Clôturer');
    if (!ok) return;
    final saved = await _save(showSuccess: false);
    if (saved == null) return;
    setState(() => _saving = true);
    try {
      final completed = await ref.read(consultationRepositoryProvider).complete(saved.id);
      ref.invalidate(consultationProvider(saved.id));
      ref.invalidate(calendarAppointmentsProvider);
      setState(() => _current = completed);
      if (mounted) AppFeedback.success(context, 'Consultation clôturée.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _current;
    return Scaffold(
      appBar: AppBar(
        title: Text(c == null ? 'Nouvelle consultation' : 'Consultation'),
        actions: [
          if (c != null)
            IconButton(
              tooltip: 'Dossier médical',
              icon: const Icon(Icons.folder_shared_outlined),
              onPressed: () => context.push('/patients/${c.patientId}/record'),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            child: Row(children: [
              const Icon(Icons.person_outline, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_patientName ?? 'Patient', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  Text(c == null ? (widget.appointmentId != null ? 'Depuis un rendez-vous' : 'Consultation sans rendez-vous')
                      : Fmt.dateTime(c.consultationDate), style: const TextStyle(color: AppColors.textSecondary)),
                ]),
              ),
              if (c != null) StatusChip(label: c.status.label, color: c.isCompleted ? AppColors.accent : AppColors.warning),
            ]),
          ),
          const SizedBox(height: 16),
          AppTextField(controller: _reason, label: 'Motif', required: true,
              validator: Validators.all([(v) => Validators.required(v, 'Le motif'), Validators.maxLength(255)])),
          formGap,
          AppTextField(controller: _symptoms, label: 'Symptômes', maxLines: 3, icon: Icons.sick_outlined),
          formGap,
          AppTextField(controller: _diagnosis, label: 'Diagnostic', maxLines: 3, icon: Icons.medical_information_outlined,
              hint: 'Obligatoire pour clôturer'),
          formGap,
          AppTextField(controller: _observations, label: 'Observations / examen clinique', maxLines: 3, icon: Icons.visibility_outlined),
          formGap,
          AppTextField(controller: _treatment, label: 'Traitement recommandé', maxLines: 3, icon: Icons.healing_outlined),
          formGap,
          AppTextField(controller: _notes, label: 'Notes privées (jamais visibles par le patient)', maxLines: 3,
              icon: Icons.lock_outline),
          const RequiredFieldsNote(),
          const SizedBox(height: 8),
          LoadingButton(label: c == null ? 'Enregistrer la consultation' : 'Enregistrer les modifications',
              loading: _saving, onPressed: _save, icon: Icons.save_outlined),
          if (c != null && !c.isCompleted) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _saving ? null : _complete,
              icon: const Icon(Icons.task_alt),
              label: const Text('Clôturer la consultation'),
            ),
          ],
          if (c != null) ...[
            const SizedBox(height: 20),
            _PrescriptionsSection(consultationId: c.id, canWrite: true),
          ],
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}

/// Lecture seule (patient, ou confrère suivant le patient). Les notes privées ne sont jamais reçues.
class _ConsultationView extends StatelessWidget {
  const _ConsultationView({required this.consultation});

  final Consultation consultation;

  @override
  Widget build(BuildContext context) {
    final c = consultation;
    return Scaffold(
      appBar: AppBar(title: const Text('Consultation')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(Fmt.dayLongYear(c.consultationDate), style: Theme.of(context).textTheme.titleMedium)),
              StatusChip(label: c.status.label, color: c.isCompleted ? AppColors.accent : AppColors.warning),
            ]),
            const SizedBox(height: 8),
            InfoRow(label: 'Patient', value: c.patientName, icon: Icons.person_outline),
            InfoRow(label: 'Médecin', value: '${c.doctorName} • ${c.specialty}', icon: Icons.medical_services_outlined),
          ]),
        ),
        const SizedBox(height: 16),
        SectionCard(title: 'Compte rendu', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextBlock(label: 'Motif', text: c.reason),
          TextBlock(label: 'Symptômes', text: c.symptoms),
          TextBlock(label: 'Diagnostic', text: c.diagnosis),
          TextBlock(label: 'Observations', text: c.observations),
          TextBlock(label: 'Traitement recommandé', text: c.recommendedTreatment),
        ])),
        const SizedBox(height: 16),
        _PrescriptionsSection(consultationId: c.id, canWrite: false),
      ]),
    );
  }
}

class _PrescriptionsSection extends ConsumerWidget {
  const _PrescriptionsSection({required this.consultationId, required this.canWrite});

  final int consultationId;
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = consultationPrescriptionsProvider(consultationId);
    return SectionCard(
      title: 'Ordonnances',
      trailing: canWrite
          ? TextButton.icon(
              onPressed: () async {
                await context.push('/prescriptions/new?consultationId=$consultationId');
                ref.invalidate(provider);
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Rédiger'),
            )
          : null,
      child: ref.watch(provider).when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(error: e),
            data: (list) => list.isEmpty
                ? const Text('Aucune ordonnance.', style: TextStyle(color: AppColors.textSecondary))
                : Column(children: [
                    for (final p in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.medication_outlined, color: p.status.color),
                        title: Text(p.number),
                        subtitle: Text(Fmt.date(p.prescriptionDate)),
                        trailing: StatusChip(label: p.status.label, color: p.status.color),
                        onTap: () async {
                          await context.push('/prescriptions/${p.id}');
                          ref.invalidate(provider);
                        },
                      ),
                  ]),
          ),
    );
  }
}
