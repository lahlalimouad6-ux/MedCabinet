import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../appointments/presentation/appointment_tile.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_models.dart';
import '../../notifications/data/notification_repository.dart';
import '../../notifications/presentation/notification_bell.dart';
import '../data/dashboard_repository.dart';
import 'charts.dart';

/// Accueil : tableau de bord adapté au rôle connecté.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final body = switch (user.role) {
      Role.admin => const _AdminDashboard(),
      Role.doctor => const _DoctorDashboard(),
      Role.secretary => const _SecretaryDashboard(),
      Role.patient => const _PatientDashboard(),
    };
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [
          const AppLogo(size: 34, showName: false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Bonjour, ${user.firstName}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text(user.role.label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
        ]),
        actions: const [NotificationBell(), SizedBox(width: 4)],
      ),
      body: body,
    );
  }
}

/// Enveloppe commune : défilement, tirer-pour-rafraîchir, marges.
class _DashboardList extends StatelessWidget {
  const _DashboardList({required this.onRefresh, required this.children});

  final Future<void> Function() onRefresh;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 16), child: c)],
        ),
      );
}

class _AdminDashboard extends ConsumerStatefulWidget {
  const _AdminDashboard();

  @override
  ConsumerState<_AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends ConsumerState<_AdminDashboard> {
  int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final provider = adminDashboardProvider(_year);
    return AsyncValueView(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      data: (d) => _DashboardList(
        onRefresh: () async {
          ref.invalidate(provider);
          ref.invalidate(unreadCountProvider);
          await ref.read(provider.future);
        },
        children: [
          StatGrid(children: [
            StatCard(label: 'Patients actifs', value: '${d.totalPatients}', icon: Icons.groups_outlined,
                onTap: () => context.go('/patients')),
            StatCard(label: 'Médecins', value: '${d.totalDoctors}', icon: Icons.medical_services_outlined,
                color: AppColors.accent, onTap: () => context.go('/doctors')),
            StatCard(label: 'Secrétaires', value: '${d.totalSecretaries}', icon: Icons.support_agent,
                color: AppColors.info, onTap: () => context.go('/users')),
            StatCard(label: 'RDV aujourd\'hui', value: '${d.appointmentsToday}', icon: Icons.today_outlined,
                onTap: () => context.push('/appointments')),
            StatCard(label: 'RDV en attente', value: '${d.pendingAppointments}', icon: Icons.pending_actions_outlined,
                color: AppColors.warning, onTap: () => context.push('/appointments')),
            StatCard(label: 'Consultations ce mois', value: '${d.consultationsThisMonth}', icon: Icons.assignment_outlined,
                color: AppColors.accent),
            StatCard(label: 'Revenus du mois', value: Fmt.money(d.revenueThisMonth), icon: Icons.account_balance_wallet_outlined,
                color: AppColors.accent),
            StatCard(label: 'Impayés (${d.unpaidInvoices} factures)', value: Fmt.money(d.unpaidAmount),
                icon: Icons.receipt_long_outlined, color: AppColors.danger, onTap: () => context.push('/invoices')),
          ]),
          SectionCard(
            title: 'Activité mensuelle',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _year--)),
              Text('$_year', style: const TextStyle(fontWeight: FontWeight.w600)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: _year >= DateTime.now().year ? null : () => setState(() => _year++),
              ),
            ]),
            child: MonthlyActivityChart(points: d.monthly),
          ),
          SectionCard(
            title: 'Revenus encaissés $_year',
            trailing: Text(Fmt.money(d.revenueThisYear), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accent)),
            child: MonthlyRevenueChart(points: d.monthly),
          ),
        ],
      ),
    );
  }
}

class _DoctorDashboard extends ConsumerWidget {
  const _DoctorDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncValueView(
        value: ref.watch(doctorDashboardProvider),
        onRetry: () => ref.invalidate(doctorDashboardProvider),
        data: (d) => _DashboardList(
          onRefresh: () async {
            ref.invalidate(doctorDashboardProvider);
            ref.invalidate(unreadCountProvider);
            await ref.read(doctorDashboardProvider.future);
          },
          children: [
            StatGrid(children: [
              StatCard(label: 'RDV aujourd\'hui', value: '${d.appointmentsToday}', icon: Icons.today_outlined,
                  onTap: () => context.go('/appointments')),
              StatCard(label: 'Mes patients', value: '${d.patientsCount}', icon: Icons.groups_outlined,
                  color: AppColors.accent, onTap: () => context.go('/patients')),
              StatCard(label: 'Consultations ce mois', value: '${d.consultationsThisMonth}', icon: Icons.assignment_outlined,
                  color: AppColors.info),
              StatCard(label: 'Consultations au total', value: '${d.consultationsTotal}', icon: Icons.history,
                  color: AppColors.neutral),
            ]),
            SectionCard(
              title: 'Planning du jour',
              trailing: TextButton(onPressed: () => context.go('/appointments'), child: const Text('Calendrier')),
              child: d.todaySchedule.isEmpty
                  ? const EmptyView(message: 'Aucun rendez-vous aujourd\'hui.', icon: Icons.event_available)
                  : Column(children: [
                      for (final a in d.todaySchedule)
                        Padding(padding: const EdgeInsets.only(bottom: 8), child: AppointmentTile(appointment: a, showDoctor: false)),
                    ]),
            ),
            SectionCard(
              title: 'Consultations récentes',
              child: d.recentConsultations.isEmpty
                  ? const EmptyView(message: 'Aucune consultation.', icon: Icons.assignment_outlined)
                  : Column(children: [
                      for (final c in d.recentConsultations)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: InitialsAvatar(initials: Fmt.initials(c.patientName)),
                          title: Text(c.patientName),
                          subtitle: Text('${Fmt.date(c.consultationDate)} • ${c.diagnosis ?? c.reason}',
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/consultations/${c.id}'),
                        ),
                    ]),
            ),
            SectionCard(title: 'Mon activité ${DateTime.now().year}', child: MonthlyActivityChart(points: d.monthly)),
          ],
        ),
      );
}

class _SecretaryDashboard extends ConsumerWidget {
  const _SecretaryDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncValueView(
        value: ref.watch(secretaryDashboardProvider),
        onRetry: () => ref.invalidate(secretaryDashboardProvider),
        data: (d) => _DashboardList(
          onRefresh: () async {
            ref.invalidate(secretaryDashboardProvider);
            ref.invalidate(unreadCountProvider);
            await ref.read(secretaryDashboardProvider.future);
          },
          children: [
            StatGrid(children: [
              StatCard(label: 'RDV aujourd\'hui', value: '${d.appointmentsToday}', icon: Icons.today_outlined,
                  onTap: () => context.go('/appointments')),
              StatCard(label: 'Demandes en attente', value: '${d.pendingAppointments}', icon: Icons.pending_actions_outlined,
                  color: AppColors.warning, onTap: () => context.go('/appointments')),
              StatCard(label: 'Nouveaux patients (mois)', value: '${d.newPatientsThisMonth}', icon: Icons.person_add_alt,
                  color: AppColors.accent, onTap: () => context.go('/patients')),
              StatCard(label: 'Impayés (${d.unpaidInvoices})', value: Fmt.money(d.unpaidAmount),
                  icon: Icons.receipt_long_outlined, color: AppColors.danger, onTap: () => context.go('/invoices')),
            ]),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.push('/appointments/new'),
                  icon: const Icon(Icons.event),
                  label: const Text('Nouveau RDV'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  onPressed: () => context.push('/patients/new'),
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Nouveau patient'),
                ),
              ),
            ]),
            SectionCard(
              title: 'Rendez-vous du jour',
              child: d.todayAppointments.isEmpty
                  ? const EmptyView(message: 'Aucun rendez-vous aujourd\'hui.', icon: Icons.event_available)
                  : Column(children: [
                      for (final a in d.todayAppointments)
                        Padding(padding: const EdgeInsets.only(bottom: 8), child: AppointmentTile(appointment: a)),
                    ]),
            ),
          ],
        ),
      );
}

class _PatientDashboard extends ConsumerWidget {
  const _PatientDashboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncValueView(
        value: ref.watch(patientDashboardProvider),
        onRetry: () => ref.invalidate(patientDashboardProvider),
        data: (d) => _DashboardList(
          onRefresh: () async {
            ref.invalidate(patientDashboardProvider);
            ref.invalidate(unreadCountProvider);
            await ref.read(patientDashboardProvider.future);
          },
          children: [
            _NextAppointmentCard(dashboard: d),
            StatGrid(children: [
              StatCard(label: 'Rendez-vous (historique)', value: '${d.totalAppointments}', icon: Icons.history,
                  onTap: () => context.go('/appointments')),
              StatCard(label: 'Factures à régler', value: Fmt.money(d.unpaidAmount), icon: Icons.receipt_long_outlined,
                  color: d.unpaidInvoices > 0 ? AppColors.danger : AppColors.accent, onTap: () => context.go('/invoices')),
            ]),
            SectionCard(
              title: 'Dernières ordonnances',
              trailing: TextButton(onPressed: () => context.go('/records'), child: const Text('Mon dossier')),
              child: d.latestPrescriptions.isEmpty
                  ? const EmptyView(message: 'Aucune ordonnance pour le moment.', icon: Icons.medication_outlined)
                  : Column(children: [
                      for (final p in d.latestPrescriptions)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: Color(0x1A16A34A),
                            child: Icon(Icons.medication_outlined, color: AppColors.accent),
                          ),
                          title: Text(p.number),
                          subtitle: Text('${Fmt.date(p.prescriptionDate)} • ${p.doctorName}'),
                          trailing: const Icon(Icons.picture_as_pdf_outlined),
                          onTap: () => context.push('/prescriptions/${p.id}'),
                        ),
                    ]),
            ),
          ],
        ),
      );
}

class _NextAppointmentCard extends StatelessWidget {
  const _NextAppointmentCard({required this.dashboard});

  final dynamic dashboard;

  @override
  Widget build(BuildContext context) {
    final next = dashboard.nextAppointment;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Prochain rendez-vous', style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        if (next == null) ...[
          const Text('Aucun rendez-vous prévu', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
        ] else ...[
          Text(Fmt.dayLong(next.startAt), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          Text('${Fmt.timeRange(next.startAt, next.endAt)} • ${next.doctorName}', style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 4),
          StatusChip(label: next.status.label, color: Colors.white),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary, minimumSize: const Size.fromHeight(44)),
              onPressed: () => context.push('/appointments/new'),
              icon: const Icon(Icons.add),
              label: const Text('Prendre RDV'),
            ),
          ),
          if (next != null) ...[
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54), minimumSize: const Size.fromHeight(44)),
                onPressed: () => context.push('/appointments/${next.id}'),
                child: const Text('Détails'),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}
