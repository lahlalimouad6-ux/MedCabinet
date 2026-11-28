import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/paged_list_view.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../patients/data/patient_models.dart';
import '../../patients/data/patient_repository.dart';
import '../../prescriptions/data/prescription_models.dart';
import '../../prescriptions/data/prescription_repository.dart';
import '../data/consultation_models.dart';
import '../data/consultation_repository.dart';

/// Dossier médical d'un patient : antécédents (modifiables par le médecin) et historique des consultations.
class MedicalRecordScreen extends ConsumerWidget {
  const MedicalRecordScreen({super.key, required this.patientId});

  final int patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final provider = medicalRecordProvider(patientId);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Dossier médical'),
          bottom: const TabBar(tabs: [Tab(text: 'Antécédents'), Tab(text: 'Consultations'), Tab(text: 'Ordonnances')]),
          actions: [
            if (user.isDoctor)
              IconButton(
                tooltip: 'Modifier les antécédents',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final record = ref.read(provider).value;
                  if (record == null) return;
                  final saved = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(builder: (_) => _RecordEditor(record: record)));
                  if (saved == true) ref.invalidate(provider);
                },
              ),
          ],
        ),
        body: TabBarView(children: [
          AsyncValueView(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            data: (r) => _RecordView(record: r),
          ),
          ConsultationHistory(patientId: user.isPatient ? null : patientId),
          PrescriptionHistory(patientId: user.isPatient ? null : patientId),
        ]),
      ),
    );
  }
}

/// Onglet « Mon dossier » du patient connecté.
class MyRecordsScreen extends ConsumerWidget {
  const MyRecordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patientId = ref.watch(currentUserProvider).patientId;
    if (patientId == null) {
      return Scaffold(appBar: AppBar(title: const Text('Mon dossier')), body: const EmptyView(message: 'Aucun dossier associé.'));
    }
    return MedicalRecordScreen(patientId: patientId);
  }
}

class _RecordView extends StatelessWidget {
  const _RecordView({required this.record});

  final MedicalRecord record;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(child: Row(children: [
          const Icon(Icons.person_outline, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(record.patientName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
          if (record.bloodGroup != null) StatusChip(label: 'Groupe ${record.bloodGroup}', color: AppColors.danger),
        ])),
        const SizedBox(height: 16),
        SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextBlock(label: 'Allergies', text: record.allergies),
          TextBlock(label: 'Maladies chroniques', text: record.chronicConditions),
          TextBlock(label: 'Antécédents médicaux', text: record.medicalHistory),
          TextBlock(label: 'Antécédents chirurgicaux', text: record.surgicalHistory),
          TextBlock(label: 'Antécédents familiaux', text: record.familyHistory),
          TextBlock(label: 'Traitements en cours', text: record.currentTreatments),
          if (record.updatedAt != null)
            Text('Mis à jour le ${Fmt.dateTime(record.updatedAt)}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ])),
      ]);
}

class _RecordEditor extends ConsumerStatefulWidget {
  const _RecordEditor({required this.record});

  final MedicalRecord record;

  @override
  ConsumerState<_RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends ConsumerState<_RecordEditor> {
  late final _fields = <String, TextEditingController>{
    'allergies': TextEditingController(text: widget.record.allergies),
    'chronicConditions': TextEditingController(text: widget.record.chronicConditions),
    'medicalHistory': TextEditingController(text: widget.record.medicalHistory),
    'surgicalHistory': TextEditingController(text: widget.record.surgicalHistory),
    'familyHistory': TextEditingController(text: widget.record.familyHistory),
    'currentTreatments': TextEditingController(text: widget.record.currentTreatments),
  };
  static const _labels = {
    'allergies': 'Allergies',
    'chronicConditions': 'Maladies chroniques',
    'medicalHistory': 'Antécédents médicaux',
    'surgicalHistory': 'Antécédents chirurgicaux',
    'familyHistory': 'Antécédents familiaux',
    'currentTreatments': 'Traitements en cours',
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(patientRepositoryProvider).updateMedicalRecord(widget.record.patientId, {
        for (final e in _fields.entries) e.key: e.value.text.trim().isEmpty ? null : e.value.text.trim(),
      });
      if (!mounted) return;
      AppFeedback.success(context, 'Dossier médical mis à jour.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Antécédents')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          for (final e in _fields.entries) ...[
            AppTextField(controller: e.value, label: _labels[e.key]!, maxLines: 3, validator: (v) =>
                v != null && v.length > 5000 ? '5000 caractères maximum.' : null),
            formGap,
          ],
          LoadingButton(label: 'Enregistrer', loading: _saving, onPressed: _save, icon: Icons.save_outlined),
        ]),
      );
}

/// Historique des consultations. patientId null = celles du patient connecté (filtré par le backend).
class ConsultationHistory extends ConsumerWidget {
  const ConsultationHistory({super.key, this.patientId});

  final int? patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(consultationRepositoryProvider);
    return PagedListView<Consultation>(
      fetch: (page) => repo.search(patientId: patientId, page: page),
      emptyMessage: 'Aucune consultation.',
      emptyIcon: Icons.assignment_outlined,
      itemBuilder: (context, c) => Card(
        child: ListTile(
          leading: const CircleAvatar(backgroundColor: Color(0x141976D2), child: Icon(Icons.assignment_outlined, color: AppColors.primary)),
          title: Text(c.diagnosis ?? c.reason, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${Fmt.date(c.consultationDate)} • ${c.doctorName}'),
          trailing: StatusChip(label: c.status.label, color: c.isCompleted ? AppColors.accent : AppColors.warning),
          onTap: () => context.push('/consultations/${c.id}'),
        ),
      ),
    );
  }
}

class PrescriptionHistory extends ConsumerWidget {
  const PrescriptionHistory({super.key, this.patientId});

  final int? patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(prescriptionRepositoryProvider);
    return PagedListView<PrescriptionSummary>(
      fetch: (page) => repo.search(patientId: patientId, page: page),
      emptyMessage: 'Aucune ordonnance.',
      emptyIcon: Icons.medication_outlined,
      itemBuilder: (context, p) => Card(
        child: ListTile(
          leading: Icon(Icons.medication_outlined, color: p.status.color),
          title: Text(p.number),
          subtitle: Text('${Fmt.date(p.prescriptionDate)} • ${p.doctorName}'),
          trailing: StatusChip(label: p.status.label, color: p.status.color),
          onTap: () => context.push('/prescriptions/${p.id}'),
        ),
      ),
    );
  }
}
