import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/storage/token_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  Intl.defaultLocale = 'fr_FR';

  final storage = TokenStorage();
  final onboardingSeen = await storage.isOnboardingSeen();

  runApp(ProviderScope(
    overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      onboardingSeenProvider.overrideWith(() => OnboardingSeen(onboardingSeen)),
    ],
    // Pas de nouvelle tentative automatique : les erreurs sont affichées avec un bouton « Réessayer ».
    retry: (_, _) => null,
    child: const MediCabinetApp(),
  ));
}
