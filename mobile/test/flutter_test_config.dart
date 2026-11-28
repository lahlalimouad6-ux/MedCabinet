import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Configuration commune à tous les tests : formats de date français, comme dans main.dart.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await initializeDateFormatting('fr_FR');
  Intl.defaultLocale = 'fr_FR';
  await testMain();
}
