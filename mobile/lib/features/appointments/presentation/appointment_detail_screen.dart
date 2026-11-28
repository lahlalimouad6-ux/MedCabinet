import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_models.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../data/appointment_models.dart';
import '../data/appointment_repository.dart';

class AppointmentDetailScreen extends ConsumerStatefulWidget {
  const AppointmentDetailScreen({super.key, required this.appointmentId});

  final int appointmentId;

  @override
  ConsumerState<AppointmentDetailScreen> createState() => _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends ConsumerState<AppointmentDetailScreen> {
  bool _busy = false;

  Future<void> _changeStatus(Appointment a, AppointmentStatus target) async {
    String? reason;
    if (target == AppointmentStatus.cancelled) {
      reason = await AppFeedback.prompt(context,
          title: 'Annuler le rendez-vous', label: 'Motif de l\'annulation', confirmLabel: 'Annuler le RDV', required: true);
      if (reason == null) return;
    } else {
      final ok = await AppFeedback.confirm(context,
          title: switch (target) {
            AppointmentStatus.confirmed => 'Confirmer le rendez-vous ?',
            AppointmentStatus.noShow => 'Marquer le patient absent ?',
            _ => 'Marquer comme terminé ?',
          },
          message: '${a.patientName} • ${Fmt.dateTime(a.startAt)}');
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(appointmentRepositoryProvider).changeStatus(a.id, target, reason: reason);
      ref.invalidate(appointmentProvider(a.id));
      ref.invalidate(calendarAppointmentsProvider);
      if (mounted) AppFeedback.success(context, 'Rendez-vous : ${target.label.toLowerCase()}.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final provider = appointmentProvider(widget.appointmentId);
    final cancelHours = ref.watch(clinicSettingsProvider).value?.patientCancelMinHours ?? 24;
    return Scaffold(
      appBar: AppBar(title: const Text('Rendez-vous')),
      body: AsyncValueView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (a) {
          final started = !a.startAt.isAfter(DateTime.now());
          final canPatientCancel = a.startAt.difference(DateTime.now()).inMinutes >= cancelHours * 60;
          return ListView(padding: const EdgeInsets.all(16), children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(Fmt.dayLongYear(a.startAt), style: Theme.of(context).textTheme.titleLarge)),
                  StatusChip(label: a.status.label, color: a.status.color),
                ]),
                const SizedBox(height: 4),
                Text(Fmt.timeRange(a.startAt, a.endAt), style: const TextStyle(fontSize: 18, color: AppColors.primary, fontWeight: FontWeight.w600)),
                const Divider(height: 28),
                InfoRow(label: 'Patient', value: a.patientName, icon: Icons.person_outline),
                if (a.patientPhone != null && !user.isPatient) InfoRow(label: 'Téléphone', value: a.patientPhone, icon: Icons.phone_outlined),
                InfoRow(label: 'Médecin', value: a.doctorName, icon: Icons.medical_services_outlined),
                InfoRow(label: 'Spécialité', value: a.specialty, icon: Icons.local_hospital_outlined),
                InfoRow(label: 'Motif', value: a.reason, icon: Icons.notes_outlined),
                if (a.cancellationReason != null)
                  InfoRow(label: 'Motif d\'annulation', value: a.cancellationReason, icon: Icons.cancel_outlined),
              ]),
            ),
            const SizedBox(height: 16),
            if (_busy) const LinearProgressIndicator(),
            ..._actions(context, a, user.role, started, canPatientCancel, cancelHours),
          ]);
        },
      ),
    );
  }

  List<Widget> _actions(BuildContext context, Appointment a, Role role, bool started, bool canPatientCancel, int cancelHours) {
    final buttons = <Widget>[];
    void add(Widget w) => buttons.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: w));
    final isStaff = role != Role.patient;

    if (a.status == AppointmentStatus.pending && isStaff) {
      add(FilledButton.icon(
        onPressed: _busy ? null : () => _changeStatus(a, AppointmentStatus.confirmed),
        icon: const Icon(Icons.check_circle_outline),
        label: const Text('Confirmer le rendez-vous'),
      ));
    }
    if (role == Role.doctor && a.consultationId != null) {
      add(FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
        onPressed: () async {
          await context.push('/consultations/${a.consultationId}');
          ref.invalidate(appointmentProvider(a.id));
        },
        icon: const Icon(Icons.assignment_outlined),
        label: const Text('Ouvrir la consultation'),
      ));
    } else if (role == Role.doctor && a.status == AppointmentStatus.confirmed) {
      add(FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
        onPressed: () async {
          await context.push('/consultations/new?appointmentId=${a.id}');
          ref.invalidate(appointmentProvider(a.id));
        },
        icon: const Icon(Icons.assignment_outlined),
        label: const Text('Démarrer la consultation'),
      ));
    }
    if ((role == Role.secretary || role == Role.admin) && a.consultationId != null) {
      add(FilledButton.icon(
        onPressed: () => context.push('/invoices/new?consultationId=${a.consultationId}'),
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('Facturer la consultation'),
      ));
    }
    if (a.status.isActive && isStaff) {
      add(OutlinedButton.icon(
        onPressed: () async {
          await context.push('/appointments/new?reschedule=${a.id}');
          ref.invalidate(appointmentProvider(a.id));
        },
        icon: const Icon(Icons.edit_calendar_outlined),
        label: const Text('Déplacer'),
      ));
    }
    if (a.status == AppointmentStatus.confirmed && started && (role == Role.doctor || role == Role.secretary || role == Role.admin)) {
      add(OutlinedButton.icon(
        onPressed: _busy ? null : () => _changeStatus(a, AppointmentStatus.completed),
        icon: const Icon(Icons.task_alt),
        label: const Text('Marquer terminé'),
      ));
      add(OutlinedButton.icon(
        onPressed: _busy ? null : () => _changeStatus(a, AppointmentStatus.noShow),
        icon: const Icon(Icons.person_off_outlined),
        label: const Text('Patient absent'),
      ));
    }
    if (a.status.isActive) {
      if (role == Role.patient && !canPatientCancel) {
        add(Text('L\'annulation en ligne est possible jusqu\'à $cancelHours h avant le rendez-vous. '
            'Contactez le cabinet pour annuler.', style: const TextStyle(color: AppColors.textSecondary)));
      } else {
        add(OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
          onPressed: _busy ? null : () => _changeStatus(a, AppointmentStatus.cancelled),
          icon: const Icon(Icons.event_busy),
          label: const Text('Annuler le rendez-vous'),
        ));
      }
    }
    return buttons;
  }
}
