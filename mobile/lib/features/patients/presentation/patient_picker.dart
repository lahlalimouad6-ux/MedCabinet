import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/paged_list_view.dart';
import '../data/patient_models.dart';
import '../data/patient_repository.dart';
import 'patient_list_screen.dart';

/// Feuille de recherche et de sélection d'un patient (prise de RDV, facture...).
Future<Patient?> showPatientPicker(BuildContext context) => showModalBottomSheet<Patient>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.9, child: _PatientPicker()),
    );

class _PatientPicker extends ConsumerStatefulWidget {
  const _PatientPicker();

  @override
  ConsumerState<_PatientPicker> createState() => _PatientPickerState();
}

class _PatientPickerState extends ConsumerState<_PatientPicker> {
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(patientRepositoryProvider);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          Expanded(child: Text('Choisir un patient', style: Theme.of(context).textTheme.titleLarge)),
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Nom, téléphone ou email', prefixIcon: Icon(Icons.search)),
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = v.trim()));
          },
        ),
      ),
      Expanded(
        child: PagedListView<Patient>(
          reloadKey: _query,
          fetch: (page) => repo.search(query: _query, page: page),
          emptyMessage: 'Aucun patient trouvé.',
          itemBuilder: (context, p) => PatientCard(patient: p, onTap: () => Navigator.pop(context, p)),
        ),
      ),
    ]);
  }
}
