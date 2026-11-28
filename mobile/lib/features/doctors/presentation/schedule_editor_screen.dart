import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../data/doctor_models.dart';
import '../data/doctor_repository.dart';

/// Édition des horaires hebdomadaires d'un médecin (plusieurs plages par jour possibles).
class ScheduleEditorScreen extends ConsumerWidget {
  const ScheduleEditorScreen({super.key, required this.doctorId});

  final int doctorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = doctorProvider(doctorId);
    return ref.watch(provider).when(
          data: (d) => _Editor(doctor: d),
          loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
        );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.doctor});

  final Doctor doctor;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final List<ScheduleItem> _items = [...?widget.doctor.schedules];
  bool _saving = false;

  Future<TimeOfDayValue?> _pickTime(TimeOfDayValue initial, String help) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
      helpText: help,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    return picked == null ? null : TimeOfDayValue(picked.hour, picked.minute);
  }

  Future<void> _addSlot(int day) async {
    final start = await _pickTime(const TimeOfDayValue(9, 0), 'Début de la plage');
    if (start == null) return;
    final end = await _pickTime(TimeOfDayValue((start.hour + 3).clamp(0, 23), start.minute), 'Fin de la plage');
    if (end == null || !mounted) return;
    if (end.compareTo(start) <= 0) {
      AppFeedback.error(context, 'L\'heure de fin doit suivre l\'heure de début.');
      return;
    }
    final overlaps = _items.any((s) => s.dayOfWeek == day && start.compareTo(s.endTime) < 0 && end.compareTo(s.startTime) > 0);
    if (overlaps) {
      AppFeedback.error(context, 'Cette plage chevauche une plage existante.');
      return;
    }
    setState(() => _items.add(ScheduleItem(dayOfWeek: day, startTime: start, endTime: end)));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(doctorRepositoryProvider).replaceSchedules(widget.doctor.id, _items);
      ref.invalidate(doctorProvider(widget.doctor.id));
      if (!mounted) return;
      AppFeedback.success(context, 'Horaires enregistrés.');
      context.pop();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Horaires • ${widget.doctor.fullName}')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Les rendez-vous ne peuvent être pris qu\'à l\'intérieur de ces plages.',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          for (var day = 1; day <= 7; day++) ...[
            SectionCard(
              title: weekDays[day - 1],
              trailing: IconButton(tooltip: 'Ajouter une plage', onPressed: () => _addSlot(day), icon: const Icon(Icons.add)),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                if (!_items.any((s) => s.dayOfWeek == day))
                  const Text('Fermé', style: TextStyle(color: AppColors.textSecondary)),
                for (final s in (_items.where((s) => s.dayOfWeek == day).toList()..sort((a, b) => a.startTime.compareTo(b.startTime))))
                  InputChip(
                    label: Text('${s.startTime} - ${s.endTime}'),
                    onDeleted: () => setState(() => _items.remove(s)),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          LoadingButton(label: 'Enregistrer les horaires', loading: _saving, onPressed: _save, icon: Icons.save_outlined),
          const SizedBox(height: 24),
        ]),
      );
}
