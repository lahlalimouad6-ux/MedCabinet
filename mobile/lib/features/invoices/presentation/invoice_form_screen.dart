import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../doctors/data/doctor_repository.dart';
import '../../patients/data/patient_models.dart';
import '../../patients/data/patient_repository.dart';
import '../../patients/presentation/patient_picker.dart';
import '../data/invoice_repository.dart';

/// Création d'une facture : depuis une consultation (montant = tarif du médecin par défaut) ou libre.
class InvoiceFormScreen extends ConsumerStatefulWidget {
  const InvoiceFormScreen({super.key, this.consultationId, this.patientId});

  final int? consultationId;
  final int? patientId;

  @override
  ConsumerState<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends ConsumerState<InvoiceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  Patient? _patient;
  int? _doctorId;
  bool _saving = false;

  bool get _fromConsultation => widget.consultationId != null;

  @override
  void initState() {
    super.initState();
    if (widget.patientId != null) {
      ref.read(patientRepositoryProvider).get(widget.patientId!).then((p) {
        if (mounted) setState(() => _patient = p);
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_fromConsultation && _patient == null) {
      AppFeedback.error(context, 'Choisissez le patient à facturer.');
      return;
    }
    setState(() => _saving = true);
    try {
      final invoice = await ref.read(invoiceRepositoryProvider).create(
            consultationId: widget.consultationId,
            patientId: _fromConsultation ? null : _patient!.id,
            doctorId: _fromConsultation ? null : _doctorId,
            totalAmount: _amount.text.trim().isEmpty ? null : Validators.parseAmount(_amount.text),
            description: _description.text.trim().isEmpty ? null : _description.text.trim(),
          );
      if (!mounted) return;
      AppFeedback.success(context, 'Facture ${invoice.number} créée.');
      context.pushReplacement('/invoices/${invoice.id}');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctors = ref.watch(activeDoctorsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvelle facture')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_fromConsultation)
            const SectionCard(child: Text('Facture de la consultation : patient et médecin sont repris automatiquement. '
                'Laissez le montant vide pour appliquer le tarif du médecin.'))
          else ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_search_outlined, color: AppColors.primary),
                title: Text(_patient?.fullName ?? 'Choisir le patient *'),
                subtitle: _patient == null ? null : Text(_patient!.phone),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final p = await showPatientPicker(context);
                  if (p != null) setState(() => _patient = p);
                },
              ),
            ),
            formGap,
            DropdownButtonFormField<int?>(
              initialValue: _doctorId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Médecin (facultatif)', prefixIcon: Icon(Icons.medical_services_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('Aucun')),
                for (final d in doctors) DropdownMenuItem(value: d.id, child: Text(d.fullName)),
              ],
              onChanged: (v) => setState(() => _doctorId = v),
            ),
          ],
          formGap,
          AppTextField(
            controller: _amount,
            label: 'Montant (DH)',
            required: !_fromConsultation,
            icon: Icons.payments_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            hint: _fromConsultation ? 'Tarif du médecin par défaut' : null,
            validator: (v) => _fromConsultation && (v == null || v.trim().isEmpty) ? null : Validators.amount(v),
          ),
          formGap,
          AppTextField(controller: _description, label: 'Désignation', icon: Icons.notes_outlined,
              hint: 'Consultation, acte...', validator: Validators.maxLength(255)),
          const RequiredFieldsNote(),
          const SizedBox(height: 8),
          LoadingButton(label: 'Créer la facture', loading: _saving, onPressed: _save, icon: Icons.receipt_long_outlined),
        ]),
      ),
    );
  }
}
