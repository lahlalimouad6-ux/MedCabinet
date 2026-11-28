import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../data/prescription_models.dart';
import '../data/prescription_repository.dart';

/// Rédaction (brouillon) ou modification d'une ordonnance avec plusieurs médicaments.
class PrescriptionFormScreen extends ConsumerWidget {
  const PrescriptionFormScreen({super.key, this.consultationId, this.prescriptionId});

  final int? consultationId;
  final int? prescriptionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (prescriptionId == null) return _PrescriptionForm(consultationId: consultationId!);
    final provider = prescriptionProvider(prescriptionId!);
    return ref.watch(provider).when(
          data: (p) => _PrescriptionForm(consultationId: p.consultationId, existing: p),
          loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
          error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e, onRetry: () => ref.invalidate(provider))),
        );
  }
}

class _ItemControllers {
  _ItemControllers([PrescriptionItem? item])
      : name = TextEditingController(text: item?.medicationName),
        dosage = TextEditingController(text: item?.dosage),
        frequency = TextEditingController(text: item?.frequency),
        duration = TextEditingController(text: item?.duration),
        instructions = TextEditingController(text: item?.instructions);

  final TextEditingController name;
  final TextEditingController dosage;
  final TextEditingController frequency;
  final TextEditingController duration;
  final TextEditingController instructions;

  PrescriptionItem toItem() => PrescriptionItem(
        medicationName: name.text.trim(),
        dosage: dosage.text.trim(),
        frequency: frequency.text.trim(),
        duration: duration.text.trim(),
        instructions: instructions.text.trim().isEmpty ? null : instructions.text.trim(),
      );

  void dispose() {
    for (final c in [name, dosage, frequency, duration, instructions]) {
      c.dispose();
    }
  }
}

class _PrescriptionForm extends ConsumerStatefulWidget {
  const _PrescriptionForm({required this.consultationId, this.existing});

  final int consultationId;
  final Prescription? existing;

  @override
  ConsumerState<_PrescriptionForm> createState() => _PrescriptionFormState();
}

class _PrescriptionFormState extends ConsumerState<_PrescriptionForm> {
  final _formKey = GlobalKey<FormState>();
  late final _recommendations = TextEditingController(text: widget.existing?.recommendations);
  late final List<_ItemControllers> _items = widget.existing == null
      ? [_ItemControllers()]
      : widget.existing!.items.map(_ItemControllers.new).toList();
  bool _saving = false;

  @override
  void dispose() {
    _recommendations.dispose();
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      AppFeedback.error(context, 'Ajoutez au moins un médicament.');
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(prescriptionRepositoryProvider);
    final rec = _recommendations.text.trim().isEmpty ? null : _recommendations.text.trim();
    final items = _items.map((i) => i.toItem()).toList();
    try {
      final saved = widget.existing == null
          ? await repo.create(widget.consultationId, rec, items)
          : await repo.update(widget.existing!.id, rec, items);
      ref.invalidate(prescriptionProvider(saved.id));
      ref.invalidate(consultationPrescriptionsProvider(widget.consultationId));
      if (!mounted) return;
      AppFeedback.success(context, 'Brouillon ${saved.number} enregistré. Vérifiez-le puis émettez-le.');
      if (widget.existing == null) {
        context.pushReplacement('/prescriptions/${saved.id}');
      } else {
        context.pop();
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? req(String? v) => (v == null || v.trim().isEmpty) ? 'Obligatoire.' : null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Nouvelle ordonnance' : 'Modifier ${widget.existing!.number}')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          for (var i = 0; i < _items.length; i++) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Row(children: [
                    CircleAvatar(radius: 13, backgroundColor: AppColors.primary,
                        child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12))),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('Médicament', style: TextStyle(fontWeight: FontWeight.w600))),
                    if (_items.length > 1)
                      IconButton(
                        tooltip: 'Retirer',
                        icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                        onPressed: () => setState(() => _items.removeAt(i).dispose()),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  AppTextField(controller: _items[i].name, label: 'Nom du médicament', required: true,
                      icon: Icons.medication_outlined, validator: Validators.all([req, Validators.maxLength(150)])),
                  formGap,
                  Row(children: [
                    Expanded(child: AppTextField(controller: _items[i].dosage, label: 'Dosage', required: true,
                        hint: '1 comprimé', validator: Validators.all([req, Validators.maxLength(100)]))),
                    const SizedBox(width: 10),
                    Expanded(child: AppTextField(controller: _items[i].duration, label: 'Durée', required: true,
                        hint: '7 jours', validator: Validators.all([req, Validators.maxLength(100)]))),
                  ]),
                  formGap,
                  AppTextField(controller: _items[i].frequency, label: 'Fréquence', required: true,
                      hint: '3 fois par jour', validator: Validators.all([req, Validators.maxLength(100)])),
                  formGap,
                  AppTextField(controller: _items[i].instructions, label: 'Instructions', hint: 'Pendant les repas',
                      validator: Validators.maxLength(255)),
                ]),
              ),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: _items.length >= 30 ? null : () => setState(() => _items.add(_ItemControllers())),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter un médicament'),
          ),
          const SizedBox(height: 16),
          AppTextField(controller: _recommendations, label: 'Recommandations', maxLines: 3, icon: Icons.tips_and_updates_outlined,
              validator: Validators.maxLength(5000)),
          const RequiredFieldsNote(),
          const SizedBox(height: 8),
          LoadingButton(label: 'Enregistrer le brouillon', loading: _saving, onPressed: _save, icon: Icons.save_outlined),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }
}
