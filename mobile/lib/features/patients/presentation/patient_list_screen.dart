import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/paged_list_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/patient_models.dart';
import '../data/patient_repository.dart';

/// Liste des patients (médecin : uniquement ses patients, filtré par le backend).
class PatientListScreen extends ConsumerStatefulWidget {
  const PatientListScreen({super.key});

  @override
  ConsumerState<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends ConsumerState<PatientListScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  Gender? _gender;
  bool _archived = false;
  int _refreshTick = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _query = value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final repo = ref.watch(patientRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(user.isDoctor ? 'Mes patients' : 'Patients')),
      floatingActionButton: user.isFrontDesk
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/patients/new');
                setState(() => _refreshTick++);
              },
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Nouveau'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: _onSearch,
            decoration: InputDecoration(
              hintText: 'Rechercher par nom, téléphone ou email',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.clear), onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    }),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final g in [null, ...Gender.values])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(g?.label ?? 'Tous'),
                  selected: _gender == g,
                  onSelected: (_) => setState(() => _gender = g),
                ),
              ),
            if (user.isFrontDesk)
              FilterChip(
                avatar: const Icon(Icons.archive_outlined, size: 18),
                label: const Text('Archivés'),
                selected: _archived,
                onSelected: (v) => setState(() => _archived = v),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: PagedListView<Patient>(
            reloadKey: (_query, _gender, _archived, _refreshTick),
            fetch: (page) => repo.search(query: _query, gender: _gender, archived: _archived, page: page),
            emptyMessage: _query.isEmpty ? 'Aucun patient.' : 'Aucun patient ne correspond à « $_query ».',
            emptyIcon: Icons.person_search_outlined,
            itemBuilder: (context, p) => PatientCard(
              patient: p,
              onTap: () async {
                await context.push('/patients/${p.id}');
                setState(() => _refreshTick++);
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class PatientCard extends StatelessWidget {
  const PatientCard({super.key, required this.patient, this.onTap, this.trailing});

  final Patient patient;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: InitialsAvatar(
            initials: Fmt.initials(patient.fullName),
            color: patient.gender == Gender.female ? const Color(0xFFDB2777) : AppColors.primary,
          ),
          title: Text(patient.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${patient.age} ans • ${patient.phone}'),
          trailing: trailing ??
              (patient.archived
                  ? const StatusChip(label: 'Archivé', color: AppColors.neutral)
                  : const Icon(Icons.chevron_right)),
        ),
      );
}
