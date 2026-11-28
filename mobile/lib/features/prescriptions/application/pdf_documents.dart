import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../../invoices/data/invoice_models.dart';
import '../data/prescription_models.dart';

/// Génération des documents PDF (ordonnance, facture) à partir des données renvoyées par l'API.
///
/// Le backend contrôle l'accès : seules les personnes autorisées reçoivent ces données.
class PdfDocuments {
  const PdfDocuments._();

  static const _blue = PdfColor.fromInt(0xFF1976D2);
  static const _green = PdfColor.fromInt(0xFF16A34A);
  static const _grey = PdfColor.fromInt(0xFF616E7C);
  static const _light = PdfColor.fromInt(0xFFF5F7FA);

  /// Les polices standard PDF ne couvrent que le Latin-1 : on remplace les autres caractères.
  static String clean(String? value) {
    if (value == null) return '';
    const replacements = {
      '’': "'", '‘': "'", '“': '"', '”': '"', '–': '-', '—': '-',
      '•': '-', '…': '...', 'œ': 'oe', 'Œ': 'OE', '€': 'EUR', ' ': ' ', ' ': ' ',
    };
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      final char = String.fromCharCode(rune);
      if (replacements.containsKey(char)) {
        buffer.write(replacements[char]);
      } else if (rune <= 0xFF) {
        buffer.write(char);
      } else {
        buffer.write('?');
      }
    }
    return buffer.toString();
  }

  static pw.Widget _header(ClinicSettings clinic) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 12),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _blue, width: 2))),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: 'Medi', style: pw.TextStyle(color: _blue, fontSize: 22, fontWeight: pw.FontWeight.bold)),
                pw.TextSpan(text: 'Cabinet', style: pw.TextStyle(color: _green, fontSize: 22, fontWeight: pw.FontWeight.bold)),
              ])),
              pw.SizedBox(height: 4),
              pw.Text(clean(clinic.clinicName), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              if (clinic.address != null) pw.Text(clean(clinic.address), style: const pw.TextStyle(color: _grey, fontSize: 10)),
              pw.Text(clean([clinic.phone, clinic.email].whereType<String>().join(' - ')),
                  style: const pw.TextStyle(color: _grey, fontSize: 10)),
            ]),
          ),
        ]),
      );

  static pw.Widget _footer(String text) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300))),
        child: pw.Text(clean(text), style: const pw.TextStyle(fontSize: 8, color: _grey), textAlign: pw.TextAlign.center),
      );

  static Future<Uint8List> prescription(Prescription p, ClinicSettings clinic) {
    final age = DateTime.now().difference(p.patientBirthDate).inDays ~/ 365;
    final doc = pw.Document(title: 'Ordonnance ${p.number}', author: 'MediCabinet');
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (_) => _header(clinic),
      footer: (context) => pw.Column(children: [
        _footer(p.legalNotice),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${context.pageNumber}/${context.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: _grey)),
        ),
      ]),
      build: (_) => [
        pw.SizedBox(height: 16),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(clean(p.doctorName), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.Text(clean(p.doctorSpecialty)),
              pw.Text('N° professionnel : ${clean(p.doctorLicenseNumber)}', style: const pw.TextStyle(fontSize: 10, color: _grey)),
            ]),
          ),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('Le ${Fmt.date(p.prescriptionDate)}'),
            pw.Text('N° ${p.number}', style: const pw.TextStyle(fontSize: 10, color: _grey)),
          ]),
        ]),
        pw.SizedBox(height: 24),
        pw.Center(child: pw.Text('ORDONNANCE', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _blue, letterSpacing: 2))),
        if (p.status == PrescriptionStatus.cancelled)
          pw.Center(child: pw.Text('ANNULÉE', style: pw.TextStyle(fontSize: 16, color: PdfColors.red, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: _light, borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Row(children: [
            pw.Text('Patient : ', style: const pw.TextStyle(color: _grey)),
            pw.Text(clean(p.patientName), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Spacer(),
            pw.Text('$age ans'),
          ]),
        ),
        pw.SizedBox(height: 20),
        for (var i = 0; i < p.items.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 14),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(width: 22, child: pw.Text('${i + 1}.', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _blue))),
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text(clean(p.items[i].medicationName), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                  pw.Text(clean('${p.items[i].dosage} - ${p.items[i].frequency} - pendant ${p.items[i].duration}')),
                  if (p.items[i].instructions != null)
                    pw.Text(clean(p.items[i].instructions), style: pw.TextStyle(fontStyle: pw.FontStyle.italic, color: _grey)),
                ]),
              ),
            ]),
          ),
        if (p.recommendations != null && p.recommendations!.trim().isNotEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Text('Recommandations', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(clean(p.recommendations)),
        ],
        pw.SizedBox(height: 48),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Column(children: [
            pw.Text('Signature et cachet du médecin', style: const pw.TextStyle(color: _grey, fontSize: 10)),
            pw.SizedBox(height: 50),
            pw.Container(width: 180, height: 1, color: PdfColors.grey400),
          ]),
        ),
      ],
    ));
    return doc.save();
  }

  static Future<Uint8List> invoice(Invoice invoice, ClinicSettings clinic) {
    final doc = pw.Document(title: 'Facture ${invoice.number}', author: 'MediCabinet');
    final payments = invoice.payments ?? const <Payment>[];
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (_) => _header(clinic),
      footer: (_) => _footer('Document généré par MediCabinet. Montants exprimés en dirhams marocains (MAD).'),
      build: (_) => [
        pw.SizedBox(height: 20),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('FACTURE', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _blue)),
              pw.Text('N° ${invoice.number}'),
              pw.Text('Date : ${Fmt.date(invoice.invoiceDate)}'),
            ]),
          ),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(color: _light, borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('Facturé à', style: const pw.TextStyle(color: _grey, fontSize: 10)),
              pw.Text(clean(invoice.patientName), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              if (invoice.doctorName != null) pw.Text(clean('Médecin : ${invoice.doctorName}'), style: const pw.TextStyle(fontSize: 10)),
            ]),
          ),
        ]),
        pw.SizedBox(height: 24),
        pw.TableHelper.fromTextArray(
          headers: ['Désignation', 'Montant'],
          data: [[clean(invoice.description ?? 'Acte médical'), Fmt.money(invoice.totalAmount)]],
          headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: _blue),
          cellAlignments: {1: pw.Alignment.centerRight},
          cellPadding: const pw.EdgeInsets.all(8),
        ),
        pw.SizedBox(height: 12),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.SizedBox(
            width: 240,
            child: pw.Column(children: [
              _totalRow('Total', invoice.totalAmount, bold: true),
              _totalRow('Déjà payé', invoice.paidAmount),
              _totalRow('Reste à payer', invoice.remainingAmount, bold: true,
                  color: invoice.remainingAmount > 0 ? PdfColors.red : _green),
            ]),
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text('Statut : ${clean(invoice.status.label)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        if (payments.isNotEmpty) ...[
          pw.SizedBox(height: 24),
          pw.Text('Historique des paiements', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Moyen', 'Référence', 'Montant'],
            data: [
              for (final p in payments)
                [Fmt.dateTime(p.paidAt), clean(p.method.label), clean(p.reference ?? '-'), Fmt.money(p.amount)],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 10),
            headerDecoration: const pw.BoxDecoration(color: _light),
            cellAlignments: {3: pw.Alignment.centerRight},
          ),
        ],
      ],
    ));
    return doc.save();
  }

  static pw.Widget _totalRow(String label, double amount, {bool bold = false, PdfColor? color}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(clean(label))),
          pw.Text(Fmt.money(amount),
              style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
        ]),
      );
}
