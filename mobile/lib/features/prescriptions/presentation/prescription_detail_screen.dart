import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../application/pdf_documents.dart';
import '../data/prescription_models.dart';
import '../data/prescription_repository.dart';
import 'pdf_preview_screen.dart';

class PrescriptionDetailScreen extends ConsumerStatefulWidget {
  const PrescriptionDetailScreen({super.key, required this.prescriptionId});

  final int prescriptionId;

  @override
  ConsumerState<PrescriptionDetailScreen> createState() => _PrescriptionDetailScreenState();
}

class _PrescriptionDetailScreenState extends ConsumerState<PrescriptionDetailScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(prescriptionProvider(widget.prescriptionId));
      ref.invalidate(consultationPrescriptionsProvider);
      if (mounted) AppFeedback.success(context, success);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPdf(Prescription p) async {
    try {
      final clinic = await ref.read(clinicSettingsProvider.future);
      if (!mounted) return;
      await PdfPreviewScreen.open(context,
          title: 'Ordonnance ${p.number}', fileName: 'ordonnance-${p.number}.pdf', generate: () => PdfDocuments.prescription(p, clinic));
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final provider = prescriptionProvider(widget.prescriptionId);
    final repo = ref.read(prescriptionRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ordonnance')),
      body: AsyncValueView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (p) {
          final isAuthor = user.isDoctor && user.doctorId == p.doctorId;
          return ListView(padding: const EdgeInsets.all(16), children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(p.number, style: Theme.of(context).textTheme.titleLarge)),
                  StatusChip(label: p.status.label, color: p.status.color),
                ]),
                const SizedBox(height: 8),
                InfoRow(label: 'Date', value: Fmt.date(p.prescriptionDate), icon: Icons.event_outlined),
                InfoRow(label: 'Patient', value: p.patientName, icon: Icons.person_outline),
                InfoRow(label: 'Médecin', value: '${p.doctorName} • ${p.doctorSpecialty}', icon: Icons.medical_services_outlined),
                if (p.diagnosis != null) InfoRow(label: 'Diagnostic', value: p.diagnosis, icon: Icons.medical_information_outlined),
              ]),
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Médicaments (${p.items.length})',
              child: Column(children: [
                for (var i = 0; i < p.items.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(radius: 14, backgroundColor: AppColors.primary,
                        child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12))),
                    title: Text(p.items[i].medicationName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      '${p.items[i].dosage} • ${p.items[i].frequency} • ${p.items[i].duration}',
                      if (p.items[i].instructions != null) p.items[i].instructions!,
                    ].join('\n')),
                  ),
              ]),
            ),
            if (p.recommendations != null && p.recommendations!.isNotEmpty) ...[
              const SizedBox(height: 16),
              SectionCard(title: 'Recommandations', child: Text(p.recommendations!)),
            ],
            const SizedBox(height: 16),
            if (_busy) const LinearProgressIndicator(),
            if (p.status != PrescriptionStatus.draft || isAuthor) ...[
              FilledButton.icon(
                onPressed: () => _openPdf(p),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(p.status == PrescriptionStatus.draft ? 'Aperçu PDF' : 'Voir / télécharger le PDF'),
              ),
              const SizedBox(height: 10),
            ],
            if (isAuthor && p.status == PrescriptionStatus.draft) ...[
              OutlinedButton.icon(
                onPressed: () async {
                  await context.push('/prescriptions/${p.id}/edit');
                  ref.invalidate(provider);
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Modifier le brouillon'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
                onPressed: _busy
                    ? null
                    : () async {
                        final ok = await AppFeedback.confirm(context,
                            title: 'Émettre l\'ordonnance ?',
                            message: 'Elle sera visible et téléchargeable par le patient, qui sera notifié. '
                                'Elle ne pourra plus être modifiée.',
                            confirmLabel: 'Émettre');
                        if (ok) await _run(() => repo.issue(p.id), 'Ordonnance émise.');
                      },
                icon: const Icon(Icons.send_outlined),
                label: const Text('Émettre l\'ordonnance'),
              ),
              const SizedBox(height: 10),
            ],
            if (isAuthor && p.status != PrescriptionStatus.cancelled)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
                onPressed: _busy
                    ? null
                    : () async {
                        final ok = await AppFeedback.confirm(context,
                            title: 'Annuler l\'ordonnance ?',
                            message: 'L\'ordonnance restera dans l\'historique avec le statut « Annulée ».',
                            confirmLabel: 'Annuler l\'ordonnance',
                            destructive: true);
                        if (ok) await _run(() => repo.cancel(p.id), 'Ordonnance annulée.');
                      },
                icon: const Icon(Icons.block),
                label: const Text('Annuler l\'ordonnance'),
              ),
            const SizedBox(height: 16),
            Text(p.legalNotice, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary), textAlign: TextAlign.center),
          ]);
        },
      ),
    );
  }
}
