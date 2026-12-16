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
import '../../auth/application/auth_controller.dart';
import '../../doctors/data/doctor_models.dart';
import '../../doctors/data/doctor_repository.dart';
import '../../doctors/presentation/doctor_list_screen.dart';
import '../../patients/data/patient_models.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/presentation/patient_picker.dart';
import '../data/appointment_models.dart';
import '../data/appointment_repository.dart';

typedef _SlotQuery = ({int doctorId, DateTime day});

final _slotsProvider = FutureProvider.autoDispose.family<List<TimeSlot>, _SlotQuery>(
    (ref, q) => ref.watch(doctorRepositoryProvider).availability(q.doctorId, q.day));

/// Prise de rendez-vous (accueil : confirmé ; patient : demande) ou déplacement d'un rendez-vous.
class AppointmentFormScreen extends ConsumerWidget {
  const AppointmentFormScreen({super.key, this.rescheduleId, this.initialPatientId, this.initialDoctorId});

  final int? rescheduleId;
  final int? initialPatientId;
  final int? initialDoctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (rescheduleId == null) {
      return _AppointmentForm(initialPatientId: initialPatientId, initialDoctorId: initialDoctorId);
    }
    final provider = appointmentProvider(rescheduleId!);
    return ref.watch(provider).when(
          data: (a) => _AppointmentForm(existing: a, initialDoctorId: a.doctorId),
          loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
        );
  }
}

class _AppointmentForm extends ConsumerStatefulWidget {
  const _AppointmentForm({this.existing, this.initialPatientId, this.initialDoctorId});

  final Appointment? existing;
  final int? initialPatientId;
  final int? initialDoctorId;

  @override
  ConsumerState<_AppointmentForm> createState() => _AppointmentFormState();
}

class _AppointmentFormState extends ConsumerState<_AppointmentForm> {
  final _formKey = GlobalKey<FormState>();
  late final _reason = TextEditingController(text: widget.existing?.reason);
  Patient? _patient;
  late int? _doctorId = widget.initialDoctorId;
  DateTime _day = _nextWorkingDay(DateTime.now());
  TimeSlot? _slot;
  bool _saving = false;

  bool get _isReschedule => widget.existing != null;

  static DateTime _nextWorkingDay(DateTime from) {
    var d = DateTime(from.year, from.month, from.day);
    while (d.weekday == DateTime.sunday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  @override
  void initState() {
    super.initState();
    final patientId = widget.initialPatientId;
    if (patientId != null) {
      ref.read(patientRepositoryProvider).get(patientId).then((p) {
        if (mounted) setState(() => _patient = p);
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final user = ref.read(currentUserProvider);
    if (!_formKey.currentState!.validate()) return;
    if (user.isFrontDesk && !_isReschedule && _patient == null) {
      AppFeedback.error(context, 'Choisissez le patient.');
      return;
    }
    if (_doctorId == null || _slot == null) {
      AppFeedback.error(context, 'Choisissez un médecin et un créneau.');
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(appointmentRepositoryProvider);
    try {
      final saved = _isReschedule
          ? await repo.reschedule(widget.existing!.id, doctorId: _doctorId!, startAt: _slot!.startAt, reason: _reason.text.trim())
          : await repo.create(
              patientId: user.isPatient ? null : _patient!.id,
              doctorId: _doctorId!,
              startAt: _slot!.startAt,
              reason: _reason.text.trim());
      ref.invalidate(calendarAppointmentsProvider);
      ref.invalidate(appointmentProvider(saved.id));
      if (!mounted) return;
      AppFeedback.success(
          context,
          _isReschedule
              ? 'Rendez-vous déplacé au ${Fmt.dateTime(saved.startAt)}.'
              : saved.status == AppointmentStatus.pending
                  ? 'Demande envoyée : le cabinet doit la confirmer.'
                  : 'Rendez-vous confirmé le ${Fmt.dateTime(saved.startAt)}.');
      if (_isReschedule) {
        context.pop();
      } else {
        context.pushReplacement('/appointments/${saved.id}');
      }
    } catch (e) {
      // Créneau pris entre-temps (409) : on rafraîchit les disponibilités.
      ref.invalidate(_slotsProvider((doctorId: _doctorId!, day: _day)));
      setState(() => _slot = null);
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final doctors = ref.watch(activeDoctorsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_isReschedule ? 'Déplacer le rendez-vous' : user.isPatient ? 'Demander un rendez-vous' : 'Nouveau rendez-vous')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_isReschedule)
            SectionCard(child: InfoRow(label: 'Patient', value: widget.existing!.patientName, icon: Icons.person_outline))
          else if (user.isFrontDesk)
            _Step(
              number: 1,
              title: 'Patient *',
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.person_search_outlined, color: AppColors.primary),
                  title: Text(_patient?.fullName ?? 'Choisir un patient'),
                  subtitle: _patient == null ? null : Text('${_patient!.age} ans • ${_patient!.phone}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final p = await showPatientPicker(context);
                    if (p != null) setState(() => _patient = p);
                  },
                ),
              ),
            ),
          _Step(
            number: user.isFrontDesk ? 2 : 1,
            title: 'Médecin *',
            child: doctors.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(activeDoctorsProvider)),
              data: (list) => Column(children: [
                for (final d in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DoctorCard(
                      doctor: d,
                      selected: d.id == _doctorId,
                      onTap: user.isDoctor && _isReschedule
                          ? null
                          : () => setState(() {
                                _doctorId = d.id;
                                _slot = null;
                              }),
                    ),
                  ),
              ]),
            ),
          ),
          _Step(
            number: user.isFrontDesk ? 3 : 2,
            title: 'Date et créneau *',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _DayStrip(selected: _day, onSelected: (d) => setState(() {
                    _day = d;
                    _slot = null;
                  })),
              const SizedBox(height: 12),
              if (_doctorId == null)
                const Text('Choisissez d\'abord un médecin.', style: TextStyle(color: AppColors.textSecondary))
              else
                ref.watch(_slotsProvider((doctorId: _doctorId!, day: _day))).when(
                      loading: () => const Padding(padding: EdgeInsets.all(16), child: LoadingView()),
                      error: (e, _) => ErrorView(error: e),
                      data: (slots) => slots.isEmpty
                          ? const Text('Aucun créneau disponible ce jour-là. Essayez une autre date.',
                              style: TextStyle(color: AppColors.textSecondary))
                          : Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final s in slots)
                                ChoiceChip(
                                  label: Text(Fmt.time(s.startAt)),
                                  selected: _slot?.startAt == s.startAt,
                                  onSelected: (_) => setState(() => _slot = s),
                                ),
                            ]),
                    ),
            ]),
          ),
          _Step(
            number: user.isFrontDesk ? 4 : 3,
            title: 'Motif *',
            child: AppTextField(
              controller: _reason,
              label: 'Motif de la consultation',
              required: true,
              maxLines: 2,
              validator: Validators.all([(v) => Validators.required(v, 'Le motif'), Validators.maxLength(255)]),
            ),
          ),
          if (user.isPatient)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Votre demande sera confirmée par le secrétariat. Vous recevrez une notification.',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
          LoadingButton(
            label: _isReschedule ? 'Déplacer le rendez-vous' : user.isPatient ? 'Envoyer la demande' : 'Confirmer le rendez-vous',
            loading: _saving,
            onPressed: _submit,
            icon: Icons.check,
          ),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.child});

  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 12, backgroundColor: AppColors.primary,
                child: Text('$number', style: const TextStyle(color: Colors.white, fontSize: 12))),
            const SizedBox(width: 8),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
          ]),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

/// Bandeau horizontal des 30 prochains jours.
class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.selected, required this.onSelected});

  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = [for (var i = 0; i < 30; i++) DateTime(today.year, today.month, today.day + i)];
    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final d = days[i];
          final isSelected = d.year == selected.year && d.month == selected.month && d.day == selected.day;
          final label = Fmt.dayLong(d).split(' ');
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelected(d),
            child: Container(
              width: 58,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
              ),
              padding: const EdgeInsets.symmetric(vertical: 4),
              // Réduit le contenu si la taille du texte est agrandie (accessibilité) au lieu de déborder.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(label[0].substring(0, 3), style: TextStyle(fontSize: 12, color: isSelected ? Colors.white70 : AppColors.textSecondary)),
                Text('${d.day}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: isSelected ? Colors.white : AppColors.textPrimary)),
                Text(Fmt.monthShort(d.month), style: TextStyle(fontSize: 11, color: isSelected ? Colors.white70 : AppColors.textSecondary)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}
