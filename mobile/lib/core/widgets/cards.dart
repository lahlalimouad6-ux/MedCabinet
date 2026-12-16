import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Logo MediCabinet (identité visuelle).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72, this.showName = true, this.light = false});

  final double size;
  final bool showName;
  final bool light;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(size * 0.28),
            boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: Stack(alignment: Alignment.center, children: [
            Icon(Icons.local_hospital_rounded, color: Colors.white, size: size * 0.55),
            Positioned(
              right: size * 0.14,
              bottom: size * 0.14,
              child: Container(
                width: size * 0.2,
                height: size * 0.2,
                decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
              ),
            ),
          ]),
        ),
        if (showName) ...[
          SizedBox(height: size * 0.2),
          RichText(
            text: TextSpan(
              style: TextStyle(fontSize: size * 0.36, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              children: [
                TextSpan(text: 'Medi', style: TextStyle(color: light ? Colors.white : AppColors.primary)),
                const TextSpan(text: 'Cabinet', style: TextStyle(color: AppColors.accent)),
              ],
            ),
          ),
        ],
      ]);
}

/// Carte de section avec titre et action facultative.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child, this.trailing, this.padding});

  final String? title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium)),
                  ?trailing,
                ]),
              ),
            child,
          ]),
        ),
      );
}

/// Indicateur chiffré du tableau de bord.
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.label, required this.value, required this.icon, this.color = AppColors.primary, this.onTap});

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 2),
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
            ]),
          ),
        ),
      );
}

/// Grille responsive de [StatCard] (2 colonnes sur téléphone, plus sur grand écran).
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth > 900 ? 4 : constraints.maxWidth > 600 ? 3 : 2;
        const spacing = 12.0;
        // Bornée à 0 : largeur disponible nulle (fenêtre web réduite, redimensionnement en cours).
        final width = ((constraints.maxWidth - spacing * (columns - 1)) / columns).clamp(0.0, double.infinity);
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final c in children) SizedBox(width: width, child: c)],
        );
      });
}

/// Pastille de statut colorée.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
      );
}

/// Ligne "libellé : valeur" des écrans de détail.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.icon});

  final String label;
  final String? value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: AppColors.textSecondary), const SizedBox(width: 10)],
          SizedBox(width: 130, child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
          Expanded(child: Text(value == null || value!.isEmpty ? '—' : value!, style: const TextStyle(fontWeight: FontWeight.w500))),
        ]),
      );
}

/// Bloc de texte médical (symptômes, diagnostic...).
class TextBlock extends StatelessWidget {
  const TextBlock({super.key, required this.label, required this.text});

  final String label;
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          const SizedBox(height: 4),
          Text(text == null || text!.trim().isEmpty ? 'Non renseigné' : text!,
              style: TextStyle(
                  color: text == null || text!.trim().isEmpty ? AppColors.textSecondary : AppColors.textPrimary,
                  fontStyle: text == null || text!.trim().isEmpty ? FontStyle.italic : FontStyle.normal)),
        ]),
      );
}

/// Avatar à initiales.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.initials, this.color = AppColors.primary, this.radius = 22});

  final String initials;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        backgroundColor: color.withValues(alpha: 0.12),
        child: Text(initials, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: radius * 0.7)),
      );
}

/// Bandeau d'information (avertissement non bloquant).
class InfoBanner extends StatelessWidget {
  const InfoBanner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, color: AppColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
        ]),
      );
}
