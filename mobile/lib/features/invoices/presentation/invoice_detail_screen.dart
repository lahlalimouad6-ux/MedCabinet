import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_controller.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../prescriptions/application/pdf_documents.dart';
import '../../prescriptions/presentation/pdf_preview_screen.dart';
import '../data/invoice_models.dart';
import '../data/invoice_repository.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  Future<void> _openPdf(BuildContext context, WidgetRef ref, Invoice invoice) async {
    try {
      final clinic = await ref.read(clinicSettingsProvider.future);
      if (!context.mounted) return;
      await PdfPreviewScreen.open(context,
          title: 'Facture ${invoice.number}', fileName: 'facture-${invoice.number}.pdf',
          generate: () => PdfDocuments.invoice(invoice, clinic));
    } catch (e) {
      if (context.mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final provider = invoiceProvider(invoiceId);
    return Scaffold(
      appBar: AppBar(title: const Text('Facture')),
      body: AsyncValueView(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (i) {
          final payments = i.payments ?? const <Payment>[];
          final progress = i.totalAmount == 0 ? 0.0 : (i.paidAmount / i.totalAmount).clamp(0.0, 1.0);
          return ListView(padding: const EdgeInsets.all(16), children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(i.number, style: Theme.of(context).textTheme.titleLarge)),
                  StatusChip(label: i.status.label, color: i.status.color),
                ]),
                const SizedBox(height: 8),
                InfoRow(label: 'Date', value: Fmt.date(i.invoiceDate), icon: Icons.event_outlined),
                InfoRow(label: 'Patient', value: i.patientName, icon: Icons.person_outline),
                InfoRow(label: 'Médecin', value: i.doctorName, icon: Icons.medical_services_outlined),
                InfoRow(label: 'Désignation', value: i.description, icon: Icons.notes_outlined),
              ]),
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Montants (${i.currency})',
              child: Column(children: [
                _AmountRow(label: 'Total', amount: i.totalAmount, bold: true),
                _AmountRow(label: 'Déjà payé', amount: i.paidAmount, color: AppColors.accent),
                _AmountRow(label: 'Reste à payer', amount: i.remainingAmount, bold: true,
                    color: i.remainingAmount > 0 ? AppColors.danger : AppColors.accent),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: progress, minHeight: 10,
                      backgroundColor: AppColors.border, color: AppColors.accent),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Paiements',
              child: payments.isEmpty
                  ? const Text('Aucun paiement enregistré.', style: TextStyle(color: AppColors.textSecondary))
                  : Column(children: [
                      for (final p in payments)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(p.method.icon, color: AppColors.primary),
                          title: Text(Fmt.money(p.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text([p.method.label, Fmt.dateTime(p.paidAt), if (p.reference != null) 'Réf. ${p.reference}',
                            if (p.receivedBy != null) 'par ${p.receivedBy}'].join(' • ')),
                        ),
                    ]),
            ),
            const SizedBox(height: 16),
            if (user.isFrontDesk && i.status != InvoiceStatus.paid) ...[
              FilledButton.icon(
                onPressed: () async {
                  final paid = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => _PaymentSheet(invoice: i),
                  );
                  if (paid == true) ref.invalidate(provider);
                },
                icon: const Icon(Icons.add_card),
                label: const Text('Enregistrer un paiement'),
              ),
              const SizedBox(height: 10),
            ],
            if (user.isFrontDesk && payments.isEmpty) ...[
              OutlinedButton.icon(
                onPressed: () async {
                  final value = await AppFeedback.prompt(context,
                      title: 'Modifier le montant', label: 'Nouveau montant (DH)', confirmLabel: 'Enregistrer',
                      validator: (v) => Validators.amount(v));
                  if (value == null || !context.mounted) return;
                  try {
                    await ref.read(invoiceRepositoryProvider).update(i.id, Validators.parseAmount(value)!, i.description);
                    ref.invalidate(provider);
                    if (context.mounted) AppFeedback.success(context, 'Montant modifié.');
                  } catch (e) {
                    if (context.mounted) AppFeedback.error(context, e);
                  }
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Modifier le montant'),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              onPressed: () => _openPdf(context, ref, i),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Voir / télécharger le PDF'),
            ),
          ]);
        },
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.amount, this.bold = false, this.color});

  final String label;
  final double amount;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(Fmt.money(amount),
              style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, color: color, fontSize: bold ? 16 : 14)),
        ]),
      );
}

/// Saisie d'un paiement. Aucune donnée de carte bancaire n'est demandée ni stockée.
class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({required this.invoice});

  final Invoice invoice;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: widget.invoice.remainingAmount.toStringAsFixed(2));
  final _reference = TextEditingController();
  PaymentMethod _method = PaymentMethod.cash;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(invoiceRepositoryProvider).addPayment(
            widget.invoice.id,
            amount: Validators.parseAmount(_amount.text)!,
            method: _method,
            reference: _reference.text.trim().isEmpty ? null : _reference.text.trim(),
          );
      if (!mounted) return;
      AppFeedback.success(context, updated.remainingAmount > 0
          ? 'Paiement enregistré. Reste à payer : ${Fmt.money(updated.remainingAmount)}.'
          : 'Facture entièrement payée.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Enregistrer un paiement', style: Theme.of(context).textTheme.titleLarge),
            Text('Reste à payer : ${Fmt.money(widget.invoice.remainingAmount)}', style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            AppTextField(
              controller: _amount,
              label: 'Montant (DH)',
              required: true,
              icon: Icons.payments_outlined,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) => Validators.amount(v, max: widget.invoice.remainingAmount),
            ),
            formGap,
            SegmentedButton<PaymentMethod>(
              segments: [for (final m in PaymentMethod.values) ButtonSegment(value: m, label: Text(m.label), icon: Icon(m.icon))],
              selected: {_method},
              onSelectionChanged: (s) => setState(() => _method = s.first),
            ),
            formGap,
            AppTextField(
              controller: _reference,
              label: _method == PaymentMethod.card ? 'N° de ticket TPE' : 'Référence',
              icon: Icons.tag,
              validator: (v) => v != null && RegExp(r'\d{13,19}').hasMatch(v.replaceAll(' ', ''))
                  ? 'Ne saisissez jamais un numéro de carte bancaire.'
                  : null,
            ),
            if (_method == PaymentMethod.card)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Seule la référence du ticket est conservée : aucune donnée de carte n\'est stockée.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ),
            const SizedBox(height: 16),
            LoadingButton(label: 'Valider le paiement', loading: _saving, onPressed: _submit, icon: Icons.check),
          ]),
        ),
      );
}
