import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../data/doctor_models.dart';
import '../data/doctor_repository.dart';

final _unavailabilitiesProvider = FutureProvider.autoDispose.family<List<Unavailability>, int>(
    (ref, id) => ref.watch(doctorRepositoryProvider).unavailabilities(id));

final _statsProvider = FutureProvider.autoDispose.family<DoctorStats, int>(
    (ref, id) => ref.watch(doctorRepositoryProvider).stats(id));

class DoctorDetailScreen extends ConsumerWidget {
  const DoctorDetailScreen({super.key, required this.doctorId});

  final int doctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final provider = doctorProvider(doctorId);
    final isSelf = user.isDoctor && user.doctorId == doctorId;
    final canManage = user.isAdmin || isSelf;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Médecin'),
        actions: [
          if (user.isAdmin)
            IconButton(
              tooltip: 'Modifier',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await context.push('/doctors/$doctorId/edit');
                ref.invalidate(provider);
              },
            ),
        ],
      ),
      body: AsyncValueView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (d) => ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            child: Row(children: [
              InitialsAvatar(initials: Fmt.initials(d.fullName), color: AppColors.accent, radius: 30),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.fullName, style: Theme.of(context).textTheme.titleLarge),
                  Text(d.specialty, style: const TextStyle(color: AppColors.textSecondary)),
                  if (!d.active) ...[const SizedBox(height: 6), const StatusChip(label: 'Inactif', color: AppColors.neutral)],
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          if ((user.isPatient || user.isFrontDesk) && d.active) ...[
            FilledButton.icon(
              onPressed: () => context.push('/appointments/new?doctorId=${d.id}'),
              icon: const Icon(Icons.event_available),
              label: const Text('Prendre rendez-vous'),
            ),
            const SizedBox(height: 16),
          ],
          SectionCard(title: 'Informations', child: Column(children: [
            InfoRow(label: 'Email', value: d.email, icon: Icons.email_outlined),
            InfoRow(label: 'Téléphone', value: d.phone, icon: Icons.phone_outlined),
            InfoRow(label: 'N° professionnel', value: d.licenseNumber, icon: Icons.badge_outlined),
            InfoRow(label: 'Durée consultation', value: '${d.consultationDurationMin} minutes', icon: Icons.timer_outlined),
            InfoRow(label: 'Tarif', value: Fmt.money(d.consultationFee), icon: Icons.payments_outlined),
          ])),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Horaires de consultation',
            trailing: canManage
                ? TextButton.icon(
                    onPressed: () async {
                      await context.push('/doctors/$doctorId/schedule');
                      ref.invalidate(provider);
                    },
                    icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                    label: const Text('Modifier'),
                  )
                : null,
            child: _ScheduleTable(schedules: d.schedules ?? const []),
          ),
          if (canManage || user.isSecretary) ...[
            const SizedBox(height: 16),
            _Unavailabilities(doctorId: doctorId, canManage: canManage),
          ],
          if (canManage) ...[
            const SizedBox(height: 16),
            _Stats(doctorId: doctorId),
          ],
          const SizedBox(height: 32),
        ]),
      ),
    );
  }
}

class _ScheduleTable extends StatelessWidget {
  const _ScheduleTable({required this.schedules});

  final List<ScheduleItem> schedules;

  @override
  Widget build(BuildContext context) {
    if (schedules.isEmpty) {
      return const Text('Aucun horaire défini : aucun rendez-vous ne peut être pris.',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(children: [
      for (var day = 1; day <= 7; day++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 100, child: Text(weekDays[day - 1], style: const TextStyle(fontWeight: FontWeight.w500))),
            Expanded(
              child: Text(
                schedules.where((s) => s.dayOfWeek == day).map((s) => '${s.startTime} - ${s.endTime}').join('   ').ifEmpty('Fermé'),
                style: TextStyle(
                    color: schedules.any((s) => s.dayOfWeek == day) ? AppColors.textPrimary : AppColors.textSecondary),
              ),
            ),
          ]),
        ),
    ]);
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _Unavailabilities extends ConsumerWidget {
  const _Unavailabilities({required this.doctorId, required this.canManage});

  final int doctorId;
  final bool canManage;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Période d\'indisponibilité',
    );
    if (range == null || !context.mounted) return;
    final reason = await AppFeedback.prompt(context, title: 'Motif', label: 'Motif (facultatif)', confirmLabel: 'Enregistrer');
    if (reason == null) return;
    try {
      await ref.read(doctorRepositoryProvider).addUnavailability(doctorId, range.start,
          DateTime(range.end.year, range.end.month, range.end.day, 23, 59), reason.isEmpty ? null : reason);
      ref.invalidate(_unavailabilitiesProvider(doctorId));
      if (context.mounted) AppFeedback.success(context, 'Indisponibilité enregistrée.');
    } catch (e) {
      if (context.mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
        title: 'Indisponibilités à venir',
        trailing: canManage
            ? IconButton(tooltip: 'Ajouter', onPressed: () => _add(context, ref), icon: const Icon(Icons.add_circle_outline))
            : null,
        child: ref.watch(_unavailabilitiesProvider(doctorId)).when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(error: e),
              data: (list) => list.isEmpty
                  ? const Text('Aucune indisponibilité prévue.', style: TextStyle(color: AppColors.textSecondary))
                  : Column(children: [
                      for (final u in list)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.beach_access_outlined, color: AppColors.warning),
                          title: Text('Du ${Fmt.dateTime(u.startAt)}'),
                          subtitle: Text('au ${Fmt.dateTime(u.endAt)}${u.reason == null ? '' : ' • ${u.reason}'}'),
                          trailing: canManage
                              ? IconButton(
                                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                                  onPressed: () async {
                                    final ok = await AppFeedback.confirm(context,
                                        title: 'Supprimer ?', message: 'Supprimer cette indisponibilité ?',
                                        confirmLabel: 'Supprimer', destructive: true);
                                    if (!ok) return;
                                    try {
                                      await ref.read(doctorRepositoryProvider).deleteUnavailability(doctorId, u.id);
                                      ref.invalidate(_unavailabilitiesProvider(doctorId));
                                    } catch (e) {
                                      if (context.mounted) AppFeedback.error(context, e);
                                    }
                                  },
                                )
                              : null,
                        ),
                    ]),
            ),
      );
}

class _Stats extends ConsumerWidget {
  const _Stats({required this.doctorId});

  final int doctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
        title: 'Statistiques',
        child: ref.watch(_statsProvider(doctorId)).when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(error: e),
              data: (s) => StatGrid(children: [
                StatCard(label: 'RDV aujourd\'hui', value: '${s.appointmentsToday}', icon: Icons.today_outlined),
                StatCard(label: 'RDV à venir', value: '${s.upcomingAppointments}', icon: Icons.upcoming_outlined, color: AppColors.info),
                StatCard(label: 'Patients suivis', value: '${s.patientsCount}', icon: Icons.groups_outlined, color: AppColors.accent),
                StatCard(label: 'Consultations (mois)', value: '${s.consultationsThisMonth}', icon: Icons.assignment_outlined),
                StatCard(label: 'Consultations (total)', value: '${s.consultationsTotal}', icon: Icons.history, color: AppColors.neutral),
                StatCard(label: 'Encaissé ce mois', value: Fmt.money(s.revenueThisMonth), icon: Icons.payments_outlined,
                    color: AppColors.accent),
              ]),
            ),
      );
}
