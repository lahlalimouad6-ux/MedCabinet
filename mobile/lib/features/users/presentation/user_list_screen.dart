import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list_view.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/data/auth_models.dart';
import '../data/user_models.dart';
import '../data/user_repository.dart';

/// Gestion des comptes (ADMIN) : création, modification, activation, suppression.
class UserListScreen extends ConsumerStatefulWidget {
  const UserListScreen({super.key});

  @override
  ConsumerState<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends ConsumerState<UserListScreen> {
  Role? _role;
  String _query = '';
  Timer? _debounce;
  int _tick = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _toggle(AppUser u) async {
    final enable = !u.enabled;
    final ok = await AppFeedback.confirm(context,
        title: enable ? 'Réactiver le compte ?' : 'Désactiver le compte ?',
        message: enable
            ? '${u.fullName} pourra de nouveau se connecter.'
            : '${u.fullName} sera immédiatement déconnecté et ne pourra plus se connecter. Ses données sont conservées.',
        confirmLabel: enable ? 'Réactiver' : 'Désactiver',
        destructive: !enable);
    if (!ok) return;
    try {
      await ref.read(userRepositoryProvider).setEnabled(u.id, enable);
      setState(() => _tick++);
      if (mounted) AppFeedback.success(context, enable ? 'Compte réactivé.' : 'Compte désactivé.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _delete(AppUser u) async {
    final ok = await AppFeedback.confirm(context,
        title: 'Supprimer définitivement ?',
        message: 'Seul un compte sans aucune donnée liée peut être supprimé. Sinon, désactivez-le.',
        confirmLabel: 'Supprimer',
        destructive: true);
    if (!ok) return;
    try {
      await ref.read(userRepositoryProvider).delete(u.id);
      setState(() => _tick++);
      if (mounted) AppFeedback.success(context, 'Compte supprimé.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final repo = ref.watch(userRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Comptes')),
      floatingActionButton: PopupMenuButton<String>(
        tooltip: 'Nouveau compte',
        onSelected: (route) async {
          await context.push(route);
          setState(() => _tick++);
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: '/users/new', child: ListTile(leading: Icon(Icons.support_agent), title: Text('Secrétaire / administrateur'))),
          PopupMenuItem(value: '/doctors/new', child: ListTile(leading: Icon(Icons.medical_services_outlined), title: Text('Médecin'))),
          PopupMenuItem(value: '/patients/new', child: ListTile(leading: Icon(Icons.person_add_alt), title: Text('Patient'))),
        ],
        child: const FloatingActionButton.extended(onPressed: null, icon: Icon(Icons.add), label: Text('Nouveau')),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            decoration: const InputDecoration(hintText: 'Nom ou email', prefixIcon: Icon(Icons.search)),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () => setState(() => _query = v.trim()));
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final r in [null, ...Role.values])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(r?.label ?? 'Tous'), selected: _role == r, onSelected: (_) => setState(() => _role = r)),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: PagedListView<AppUser>(
            reloadKey: (_role, _query, _tick),
            fetch: (page) => repo.search(role: _role, query: _query, page: page),
            emptyMessage: 'Aucun compte.',
            itemBuilder: (context, u) => Card(
              child: ListTile(
                leading: InitialsAvatar(initials: Fmt.initials(u.fullName), color: u.enabled ? AppColors.primary : AppColors.neutral),
                title: Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${u.role.label} • ${u.email}', maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!u.enabled) const StatusChip(label: 'Désactivé', color: AppColors.danger),
                  PopupMenuButton<String>(
                    onSelected: (action) async {
                      switch (action) {
                        case 'edit':
                          await context.push('/users/${u.id}/edit');
                          setState(() => _tick++);
                        case 'toggle':
                          await _toggle(u);
                        case 'delete':
                          await _delete(u);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                      if (u.id != me.id) PopupMenuItem(value: 'toggle', child: Text(u.enabled ? 'Désactiver' : 'Réactiver')),
                      if (u.id != me.id) const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                    ],
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
