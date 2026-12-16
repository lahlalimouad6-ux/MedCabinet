import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/legacy_material.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../doctors/data/doctor_repository.dart';
import '../data/appointment_models.dart';
import '../data/appointment_repository.dart';
import 'appointment_tile.dart';

/// Calendrier des rendez-vous (périmètre selon le rôle, filtre par médecin pour l'accueil).
class AppointmentCalendarScreen extends ConsumerStatefulWidget {
  const AppointmentCalendarScreen({super.key});

  @override
  ConsumerState<AppointmentCalendarScreen> createState() => _AppointmentCalendarScreenState();
}

class _AppointmentCalendarScreenState extends ConsumerState<AppointmentCalendarScreen> {
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();
  CalendarFormat _format = CalendarFormat.month;
  int? _doctorId;
  bool _activeOnly = false;

  CalendarQuery get _query => (month: DateTime(_focused.year, _focused.month), doctorId: _doctorId);

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final provider = calendarAppointmentsProvider(_query);
    final appointments = ref.watch(provider);
    final all = appointments.value ?? const <Appointment>[];
    List<Appointment> eventsOf(DateTime day) => all.where((a) => isSameDay(a.startAt, day)).toList();
    final dayList = eventsOf(_selected).where((a) => !_activeOnly || a.status.isActive).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(user.isDoctor ? 'Mon planning' : 'Rendez-vous'),
        actions: [
          IconButton(
            tooltip: 'Aujourd\'hui',
            icon: const Icon(Icons.today),
            onPressed: () => setState(() {
              _focused = DateTime.now();
              _selected = DateTime.now();
            }),
          ),
        ],
      ),
      floatingActionButton: user.isDoctor
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/appointments/new');
                ref.invalidate(calendarAppointmentsProvider);
              },
              icon: const Icon(Icons.add),
              label: Text(user.isPatient ? 'Demander un RDV' : 'Nouveau RDV'),
            ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(provider),
        child: ListView(padding: const EdgeInsets.only(bottom: 96), children: [
          if (user.isFrontDesk) _DoctorFilter(value: _doctorId, onChanged: (id) => setState(() => _doctorId = id)),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LegacyMaterialSurface(
                child: TableCalendar<Appointment>(
                  locale: 'fr_FR',
                  firstDay: DateTime(2020),
                  lastDay: DateTime(DateTime.now().year + 2, 12, 31),
                  focusedDay: _focused,
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  calendarFormat: _format,
                  availableCalendarFormats: const {CalendarFormat.month: 'Mois', CalendarFormat.twoWeeks: '2 sem.', CalendarFormat.week: 'Semaine'},
                  onFormatChanged: (f) => setState(() => _format = f),
                  selectedDayPredicate: (d) => isSameDay(d, _selected),
                  eventLoader: eventsOf,
                  onDaySelected: (selected, focused) => setState(() {
                    _selected = selected;
                    _focused = focused;
                  }),
                  onPageChanged: (focused) => setState(() => _focused = focused),
                  headerStyle: const HeaderStyle(titleCentered: true, formatButtonShowsNext: false),
                  calendarStyle: CalendarStyle(
                    todayDecoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.25), shape: BoxShape.circle),
                    todayTextStyle: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
                    selectedDecoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                    markerDecoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                    markersMaxCount: 3,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [
              Expanded(child: Text(Fmt.dayLongYear(_selected), style: Theme.of(context).textTheme.titleMedium)),
              FilterChip(
                label: const Text('Actifs'),
                selected: _activeOnly,
                onSelected: (v) => setState(() => _activeOnly = v),
              ),
            ]),
          ),
          if (appointments.isLoading && !appointments.hasValue)
            const Padding(padding: EdgeInsets.all(32), child: LoadingView())
          else if (appointments.hasError)
            ErrorView(error: appointments.error!, onRetry: () => ref.invalidate(provider))
          else if (dayList.isEmpty)
            const SizedBox(height: 200, child: EmptyView(message: 'Aucun rendez-vous ce jour.', icon: Icons.event_available))
          else
            for (final a in dayList)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: AppointmentTile(appointment: a, showPatient: !user.isPatient, showDoctor: !user.isDoctor),
              ),
        ]),
      ),
    );
  }
}

class _DoctorFilter extends ConsumerWidget {
  const _DoctorFilter({required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctors = ref.watch(activeDoctorsProvider).value ?? const [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: DropdownButtonFormField<int?>(
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Médecin', prefixIcon: Icon(Icons.medical_services_outlined)),
        items: [
          const DropdownMenuItem(value: null, child: Text('Tous les médecins')),
          for (final d in doctors) DropdownMenuItem(value: d.id, child: Text('${d.fullName} • ${d.specialty}')),
        ],
        onChanged: onChanged,
      ),
    );
  }
}
