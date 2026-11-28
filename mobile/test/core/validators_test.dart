import 'package:flutter_test/flutter_test.dart';
import 'package:medicabinet/core/utils/formatters.dart';
import 'package:medicabinet/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('pas-un-email'), 'Adresse email invalide.');
      expect(Validators.email('patient@demo.medicabinet.ma'), isNull);
      expect(Validators.email('', optional: true), isNull);
    });

    test('mot de passe : 8 caractères, une lettre et un chiffre (comme le backend)', () {
      expect(Validators.password('abc'), isNotNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
      expect(Validators.password('Demo@2026'), isNull);
    });

    test('téléphone', () {
      expect(Validators.phone('abc'), isNotNull);
      expect(Validators.phone('0612345678'), isNull);
      expect(Validators.phone('+212 6 12 34 56 78'), isNull);
      expect(Validators.phone('', optional: true), isNull);
    });

    test('montant : positif, 2 décimales, virgule acceptée, plafond', () {
      expect(Validators.amount(''), isNotNull);
      expect(Validators.amount('0'), isNotNull);
      expect(Validators.amount('-5'), isNotNull);
      expect(Validators.amount('12.345'), '2 décimales maximum.');
      expect(Validators.amount('150,50'), isNull);
      expect(Validators.parseAmount('150,50'), 150.5);
      expect(Validators.amount('200', max: 150), 'Le montant dépasse le reste à payer.');
      expect(Validators.amount('150', max: 150), isNull);
    });

    test('confirmation du mot de passe', () {
      final validator = Validators.confirm(() => 'Secret123');
      expect(validator('Secret123'), isNull);
      expect(validator('autre'), isNotNull);
    });
  });

  group('Fmt.money (dirhams)', () {
    test('séparateur de milliers et 2 décimales', () {
      expect(Fmt.money(0), '0,00 DH');
      expect(Fmt.money(250), '250,00 DH');
      expect(Fmt.money(1250.5), '1 250,50 DH');
      expect(Fmt.money(1234567.891), '1 234 567,89 DH');
      expect(Fmt.money(-40), '-40,00 DH');
    });

    test('date-heure au format attendu par l\'API', () {
      expect(Fmt.apiDateTime(DateTime(2026, 12, 7, 9, 5)), '2026-12-07T09:05:00');
      expect(Fmt.apiDate(DateTime(2026, 1, 3)), '2026-01-03');
    });

    test('initiales', () {
      expect(Fmt.initials('Dr Karim Alaoui'), 'KA');
      expect(Fmt.initials('Amine'), 'A');
    });
  });
}
