import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class MediCabinetApp extends ConsumerWidget {
  const MediCabinetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'MediCabinet',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        routerConfig: ref.watch(routerProvider),
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Certains paquets (fl_chart, table_calendar, printing) utilisent encore
        // package:flutter/material.dart : le pont leur transmet thème et traductions.
        // Utilitaire de migration volontairement temporaire (à retirer quand ces paquets auront migré).
        // ignore: deprecated_member_use
        builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
      );
}
