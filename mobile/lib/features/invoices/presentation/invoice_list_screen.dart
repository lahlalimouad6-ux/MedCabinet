import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/paged_list_view.dart';
import '../../auth/application/auth_controller.dart';
import '../data/invoice_models.dart';
import '../data/invoice_repository.dart';

enum _InvoiceFilter { all, unpaid, paid }

class InvoiceListScreen extends ConsumerStatefulWidget {
  const InvoiceListScreen({super.key});

  @override
  ConsumerState<InvoiceListScreen> createState() => _InvoiceListScreenState();
}

class _InvoiceListScreenState extends ConsumerState<InvoiceListScreen> {
  _InvoiceFilter _filter = _InvoiceFilter.all;
  int _tick = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final repo = ref.watch(invoiceRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(user.isPatient ? 'Mes factures' : 'Factures')),
      floatingActionButton: user.isFrontDesk
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/invoices/new');
                setState(() => _tick++);
              },
              icon: const Icon(Icons.add),
              label: const Text('Nouvelle facture'),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SegmentedButton<_InvoiceFilter>(
            segments: const [
              ButtonSegment(value: _InvoiceFilter.all, label: Text('Toutes')),
              ButtonSegment(value: _InvoiceFilter.unpaid, label: Text('Impayées'), icon: Icon(Icons.warning_amber_rounded)),
              ButtonSegment(value: _InvoiceFilter.paid, label: Text('Payées')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
        ),
        Expanded(
          child: PagedListView<Invoice>(
            reloadKey: (_filter, _tick),
            fetch: (page) => repo.search(
              unpaidOnly: _filter == _InvoiceFilter.unpaid,
              status: _filter == _InvoiceFilter.paid ? InvoiceStatus.paid : null,
              page: page,
            ),
            emptyMessage: _filter == _InvoiceFilter.unpaid ? 'Aucune facture impayée.' : 'Aucune facture.',
            emptyIcon: Icons.receipt_long_outlined,
            itemBuilder: (context, i) => InvoiceCard(invoice: i, onReturn: () => setState(() => _tick++)),
          ),
        ),
      ]),
    );
  }
}

class InvoiceCard extends StatelessWidget {
  const InvoiceCard({super.key, required this.invoice, this.onReturn});

  final Invoice invoice;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await context.push('/invoices/${invoice.id}');
            onReturn?.call();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: invoice.status.color.withValues(alpha: 0.12),
                child: Icon(Icons.receipt_long_outlined, color: invoice.status.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(invoice.number, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${invoice.patientName} • ${Fmt.date(invoice.invoiceDate)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 4),
                  StatusChip(label: invoice.status.label, color: invoice.status.color),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(Fmt.money(invoice.totalAmount), style: const TextStyle(fontWeight: FontWeight.w700)),
                if (invoice.remainingAmount > 0)
                  Text('Reste ${Fmt.money(invoice.remainingAmount)}', style: const TextStyle(color: AppColors.danger, fontSize: 12)),
              ]),
            ]),
          ),
        ),
      );
}
