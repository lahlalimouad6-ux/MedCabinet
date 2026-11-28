import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/application/auth_controller.dart';
import '../auth/data/auth_models.dart';

class NavTab {
  const NavTab(this.path, this.label, this.icon, this.selectedIcon);

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Onglets de la barre de navigation, propres à chaque rôle.
List<NavTab> tabsFor(Role role) => switch (role) {
      Role.admin => const [
          NavTab('/home', 'Accueil', Icons.dashboard_outlined, Icons.dashboard),
          NavTab('/users', 'Comptes', Icons.manage_accounts_outlined, Icons.manage_accounts),
          NavTab('/doctors', 'Médecins', Icons.medical_services_outlined, Icons.medical_services),
          NavTab('/patients', 'Patients', Icons.groups_outlined, Icons.groups),
          NavTab('/more', 'Plus', Icons.menu, Icons.menu_open),
        ],
      Role.doctor => const [
          NavTab('/home', 'Accueil', Icons.dashboard_outlined, Icons.dashboard),
          NavTab('/appointments', 'Planning', Icons.calendar_month_outlined, Icons.calendar_month),
          NavTab('/patients', 'Patients', Icons.groups_outlined, Icons.groups),
          NavTab('/notifications', 'Alertes', Icons.notifications_outlined, Icons.notifications),
          NavTab('/profile', 'Profil', Icons.person_outline, Icons.person),
        ],
      Role.secretary => const [
          NavTab('/home', 'Accueil', Icons.dashboard_outlined, Icons.dashboard),
          NavTab('/appointments', 'Rendez-vous', Icons.calendar_month_outlined, Icons.calendar_month),
          NavTab('/patients', 'Patients', Icons.groups_outlined, Icons.groups),
          NavTab('/invoices', 'Factures', Icons.receipt_long_outlined, Icons.receipt_long),
          NavTab('/profile', 'Profil', Icons.person_outline, Icons.person),
        ],
      Role.patient => const [
          NavTab('/home', 'Accueil', Icons.home_outlined, Icons.home),
          NavTab('/appointments', 'Rendez-vous', Icons.calendar_month_outlined, Icons.calendar_month),
          NavTab('/records', 'Dossier', Icons.folder_shared_outlined, Icons.folder_shared),
          NavTab('/invoices', 'Factures', Icons.receipt_long_outlined, Icons.receipt_long),
          NavTab('/profile', 'Profil', Icons.person_outline, Icons.person),
        ],
    };

/// Structure commune des écrans principaux : contenu + barre de navigation du rôle.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = tabsFor(ref.watch(currentUserProvider).role);
    final index = tabs.indexWhere((t) => location == t.path || location.startsWith('${t.path}/'));
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index < 0 ? 0 : index,
        onDestinationSelected: (i) => context.go(tabs[i].path),
        destinations: [
          for (final t in tabs) NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: t.label),
        ],
      ),
    );
  }
}
