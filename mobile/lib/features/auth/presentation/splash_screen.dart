import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/cards.dart';

/// Écran affiché pendant la vérification de la session (redirection gérée par le routeur).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: AppColors.secondary,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AppLogo(size: 96),
            SizedBox(height: 12),
            Text('Gestion de cabinet médical', style: TextStyle(color: AppColors.textSecondary)),
            SizedBox(height: 40),
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          ]),
        ),
      );
}
