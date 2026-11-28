import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/paged_list_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/doctor_models.dart';
import '../data/doctor_repository.dart';

class DoctorListScreen extends ConsumerStatefulWidget {
  const DoctorListScreen({super.key});

  @override
  ConsumerState<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends ConsumerState<DoctorListScreen> {
  String? _specialty;
  int _tick = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final repo = ref.watch(doctorRepositoryProvider);
    final specialties = ref.watch(specialtiesProvider).value ?? const <String>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Médecins')),
      floatingActionButton: user.isAdmin
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/doctors/new');
                setState(() => _tick++);
              },
              icon: const Icon(Icons.add),
              label: const Text('Nouveau médecin'),
            )
          : null,
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            for (final s in [null, ...specialties])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(s ?? 'Toutes les spécialités'),
                  selected: _specialty == s,
                  onSelected: (_) => setState(() => _specialty = s),
                ),
              ),
          ]),
        ),
        Expanded(
          child: PagedListView<Doctor>(
            reloadKey: (_specialty, _tick),
            fetch: (page) => repo.search(specialty: _specialty, page: page),
            emptyMessage: 'Aucun médecin.',
            emptyIcon: Icons.medical_services_outlined,
            itemBuilder: (context, d) => DoctorCard(
              doctor: d,
              onTap: () async {
                await context.push('/doctors/${d.id}');
                setState(() => _tick++);
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class DoctorCard extends StatelessWidget {
  const DoctorCard({super.key, required this.doctor, this.onTap, this.selected = false});

  final Doctor doctor;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Card(
        shape: selected
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.primary, width: 2))
            : null,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: InitialsAvatar(initials: Fmt.initials(doctor.fullName), color: AppColors.accent),
          title: Text(doctor.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${doctor.specialty} • ${doctor.consultationDurationMin} min • ${Fmt.money(doctor.consultationFee)}'),
          trailing: doctor.active
              ? (selected ? const Icon(Icons.check_circle, color: AppColors.primary) : const Icon(Icons.chevron_right))
              : const StatusChip(label: 'Inactif', color: AppColors.neutral),
        ),
      );
}
