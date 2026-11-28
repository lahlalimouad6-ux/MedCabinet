import 'package:flutter_test/flutter_test.dart';
import 'package:medicabinet/features/dashboard/data/dashboard_models.dart';
import 'package:medicabinet/features/invoices/data/invoice_models.dart';
import 'package:medicabinet/features/prescriptions/application/pdf_documents.dart';
import 'package:medicabinet/features/prescriptions/data/prescription_models.dart';

void main() {
  const clinic = ClinicSettings(
    clinicName: 'Cabinet MediCabinet (démonstration)',
    address: '12, rue Fictive, Casablanca',
    phone: '0522 00 00 00',
    patientCancelMinHours: 24,
    defaultConsultationFee: 250,
  );

  test('les caractères hors Latin-1 sont remplacés (polices PDF standard)', () {
    expect(PdfDocuments.clean('Cœur • l’œil — test'), "Coeur - l'oeil - test");
    expect(PdfDocuments.clean('Fièvre 38,5 °C'), 'Fièvre 38,5 °C');
    expect(PdfDocuments.clean('漢字'), '??');
  });

  test('ordonnance PDF générée avec plusieurs médicaments', () async {
    final prescription = Prescription.fromJson({
      'id': 1, 'number': 'ORD-2026-000001', 'status': 'ISSUED', 'prescriptionDate': '2026-11-27',
      'issuedAt': '2026-11-27T10:00:00', 'consultationId': 3, 'diagnosis': 'Rhinopharyngite (fictif)',
      'patientId': 2, 'patientName': 'Amine Patient-Démo', 'patientBirthDate': '1990-05-14',
      'doctorId': 4, 'doctorName': 'Dr Karim Alaoui (démo)', 'doctorSpecialty': 'Médecine générale',
      'doctorLicenseNumber': 'DEMO-MG-001', 'recommendations': 'Repos • hydratation',
      'items': [
        {'medicationName': 'Paracétamol 1 g', 'dosage': '1 comprimé', 'frequency': '3 fois par jour', 'duration': '5 jours',
          'instructions': 'Pendant les repas'},
        {'medicationName': 'Sirop', 'dosage': '1 cuillère', 'frequency': '3 fois par jour', 'duration': '5 jours', 'instructions': null},
      ],
      'legalNotice': 'Document généré par MediCabinet à titre de démonstration.',
    });
    final bytes = await PdfDocuments.prescription(prescription, clinic);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('facture PDF générée avec historique de paiements', () async {
    final invoice = Invoice.fromJson({
      'id': 1, 'number': 'FAC-2026-000010', 'patientId': 2, 'patientName': 'Amine Patient-Démo', 'doctorId': 4,
      'doctorName': 'Dr Karim Alaoui (démo)', 'consultationId': 3, 'invoiceDate': '2026-11-27',
      'description': 'Consultation', 'totalAmount': 250.0, 'paidAmount': 100.0, 'remainingAmount': 150.0,
      'status': 'PARTIALLY_PAID', 'currency': 'MAD',
      'payments': [
        {'id': 1, 'amount': 100.0, 'method': 'CASH', 'reference': null, 'paidAt': '2026-11-27T10:30:00', 'receivedBy': 'Salma Démo'},
      ],
    });
    expect(invoice.status, InvoiceStatus.partiallyPaid);
    final bytes = await PdfDocuments.invoice(invoice, clinic);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
