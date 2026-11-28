import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/paged_list_view.dart';
import '../dashboard/data/dashboard_models.dart';
import '../dashboard/data/dashboard_repository.dart';

/// Menu « Plus » de l'administrateur.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String title, String subtitle, String route) => Card(
          child: ListTile(
            leading: CircleAvatar(backgroundColor: AppColors.primary.withValues(alpha: 0.1), child: Icon(icon, color: AppColors.primary)),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(route),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Plus')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        tile(Icons.calendar_month_outlined, 'Rendez-vous', 'Calendrier et planning des médecins', '/appointments'),
        const SizedBox(height: 10),
        tile(Icons.receipt_long_outlined, 'Factures', 'Facturation, paiements et impayés', '/invoices'),
        const SizedBox(height: 10),
        tile(Icons.notifications_outlined, 'Notifications', 'Historique des notifications', '/notifications'),
        const SizedBox(height: 10),
        tile(Icons.settings_outlined, 'Paramètres du cabinet', 'Coordonnées, délai d\'annulation, tarif', '/settings'),
        const SizedBox(height: 10),
        tile(Icons.policy_outlined, 'Journal d\'audit', 'Accès et modifications sensibles', '/audit'),
        const SizedBox(height: 10),
        tile(Icons.person_outline, 'Mon profil', 'Informations, mot de passe, déconnexion', '/profile'),
      ]),
    );
  }
}

/// Journal d'audit (ADMIN).
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  String? _entity;

  static const _entities = {
    null: 'Tout',
    'CONSULTATION': 'Consultations',
    'MEDICAL_RECORD': 'Dossiers',
    'APPOINTMENT': 'Rendez-vous',
    'INVOICE': 'Factures',
    'USER': 'Comptes',
    'PRESCRIPTION': 'Ordonnances',
  };

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(dashboardRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Journal d\'audit')),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            for (final e in _entities.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(e.value), selected: _entity == e.key, onSelected: (_) => setState(() => _entity = e.key)),
              ),
          ]),
        ),
        Expanded(
          child: PagedListView<AuditEntry>(
            reloadKey: _entity,
            fetch: (page) => repo.audit(entityType: _entity, page: page),
            emptyMessage: 'Aucune entrée.',
            itemBuilder: (context, a) => Card(
              child: ListTile(
                leading: Icon(_icon(a.action), color: AppColors.primary),
                title: Text('${a.action} • ${a.entityType}${a.entityId == null ? '' : ' #${a.entityId}'}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text([
                  '${a.actorName}${a.actorRole == null ? '' : ' (${a.actorRole})'} • ${Fmt.dateTime(a.createdAt)}',
                  if (a.details != null) a.details!,
                ].join('\n')),
                trailing: a.action == 'READ_MEDICAL' ? const StatusChip(label: 'Lecture', color: AppColors.info) : null,
              ),
            ),
          ),
        ),
      ]),
    );
  }

  static IconData _icon(String action) => switch (action) {
        'LOGIN' || 'LOGOUT' => Icons.login,
        'LOGIN_FAILED' || 'TOKEN_REUSE_DETECTED' => Icons.gpp_maybe_outlined,
        'READ_MEDICAL' => Icons.visibility_outlined,
        'PAYMENT' => Icons.payments_outlined,
        'DELETE' => Icons.delete_outline,
        'CREATE' => Icons.add_circle_outline,
        _ => Icons.edit_outlined,
      };
}
