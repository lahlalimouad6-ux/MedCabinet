import 'package:intl/intl.dart';

/// Formatage des dates (fuseau local du téléphone) et des montants en dirhams.
class Fmt {
  const Fmt._();

  static final _date = DateFormat('dd/MM/yyyy', 'fr_FR');
  static final _time = DateFormat('HH:mm', 'fr_FR');
  static final _dateTime = DateFormat("dd/MM/yyyy 'à' HH:mm", 'fr_FR');
  static final _dayLong = DateFormat('EEEE d MMMM', 'fr_FR');
  static final _dayLongYear = DateFormat('EEEE d MMMM yyyy', 'fr_FR');
  static final _month = DateFormat('MMM', 'fr_FR');
  static final _apiDate = DateFormat('yyyy-MM-dd');

  static String date(DateTime? d) => d == null ? '—' : _date.format(d);
  static String time(DateTime? d) => d == null ? '—' : _time.format(d);
  static String dateTime(DateTime? d) => d == null ? '—' : _dateTime.format(d);
  static String dayLong(DateTime d) => _capitalize(_dayLong.format(d));
  static String dayLongYear(DateTime d) => _capitalize(_dayLongYear.format(d));
  static String monthShort(int month) => _month.format(DateTime(2000, month));
  static String timeRange(DateTime start, DateTime end) => '${time(start)} - ${time(end)}';

  /// Date au format attendu par l'API (`2026-12-17`).
  static String apiDate(DateTime d) => _apiDate.format(d);

  /// Date-heure locale au format ISO sans fuseau (`2026-12-17T09:30:00`), comme le backend.
  static String apiDateTime(DateTime d) =>
      '${apiDate(d)}T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:00';

  /// Montant en dirhams : `1 250,00 DH`.
  ///
  /// Séparateurs écrits à la main (espace simple) : le séparateur insécable fin d'intl
  /// n'existe pas dans les polices standard des PDF.
  static String money(num? amount) {
    final value = (amount ?? 0).toDouble();
    final negative = value < 0;
    final cents = (value.abs() * 100).round();
    final whole = (cents ~/ 100).toString();
    final buffer = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(whole[i]);
    }
    final decimals = (cents % 100).toString().padLeft(2, '0');
    return '${negative ? '-' : ''}$buffer,$decimals DH';
  }

  static String initials(String name) {
    final parts = name.replaceFirst('Dr ', '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  static String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
