import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/json.dart';

enum InvoiceStatus {
  unpaid('UNPAID', 'Impayée', AppColors.danger),
  partiallyPaid('PARTIALLY_PAID', 'Partiellement payée', AppColors.warning),
  paid('PAID', 'Payée', AppColors.accent);

  const InvoiceStatus(this.api, this.label, this.color);

  final String api;
  final String label;
  final Color color;

  static InvoiceStatus fromApi(String value) => InvoiceStatus.values.firstWhere((s) => s.api == value);
}

enum PaymentMethod {
  cash('CASH', 'Espèces', Icons.payments_outlined),
  card('CARD', 'Carte bancaire', Icons.credit_card),
  other('OTHER', 'Autre', Icons.more_horiz);

  const PaymentMethod(this.api, this.label, this.icon);

  final String api;
  final String label;
  final IconData icon;

  static PaymentMethod fromApi(String value) => PaymentMethod.values.firstWhere((m) => m.api == value);
}

class Payment {
  const Payment({
    required this.id,
    required this.amount,
    required this.method,
    this.reference,
    required this.paidAt,
    this.receivedBy,
  });

  final int id;
  final double amount;
  final PaymentMethod method;
  final String? reference;
  final DateTime paidAt;
  final String? receivedBy;

  factory Payment.fromJson(Json json) => Payment(
        id: json['id'] as int,
        amount: toDouble(json['amount']),
        method: PaymentMethod.fromApi(json['method'] as String),
        reference: json['reference'] as String?,
        paidAt: parseDateRequired(json['paidAt']),
        receivedBy: json['receivedBy'] as String?,
      );
}

class Invoice {
  const Invoice({
    required this.id,
    required this.number,
    required this.patientId,
    required this.patientName,
    this.doctorId,
    this.doctorName,
    this.consultationId,
    required this.invoiceDate,
    this.description,
    required this.totalAmount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.status,
    required this.currency,
    this.payments,
  });

  final int id;
  final String number;
  final int patientId;
  final String patientName;
  final int? doctorId;
  final String? doctorName;
  final int? consultationId;
  final DateTime invoiceDate;
  final String? description;
  final double totalAmount;
  final double paidAmount;
  final double remainingAmount;
  final InvoiceStatus status;
  final String currency;

  /// Présent uniquement dans le détail (GET /invoices/{id}).
  final List<Payment>? payments;

  factory Invoice.fromJson(Json json) => Invoice(
        id: json['id'] as int,
        number: json['number'] as String,
        patientId: json['patientId'] as int,
        patientName: json['patientName'] as String,
        doctorId: toIntOrNull(json['doctorId']),
        doctorName: json['doctorName'] as String?,
        consultationId: toIntOrNull(json['consultationId']),
        invoiceDate: parseDateRequired(json['invoiceDate']),
        description: json['description'] as String?,
        totalAmount: toDouble(json['totalAmount']),
        paidAmount: toDouble(json['paidAmount']),
        remainingAmount: toDouble(json['remainingAmount']),
        status: InvoiceStatus.fromApi(json['status'] as String),
        currency: json['currency'] as String? ?? 'MAD',
        payments: json['payments'] == null ? null : parseList(json['payments'], Payment.fromJson),
      );
}
