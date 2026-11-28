import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/paged_list_view.dart';
import '../data/notification_models.dart';
import '../data/notification_repository.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;
  int _tick = 0;

  Future<void> _open(AppNotification n) async {
    final repo = ref.read(notificationRepositoryProvider);
    if (!n.read) {
      try {
        await repo.markAsRead(n.id);
        ref.invalidate(unreadCountProvider);
      } catch (_) {
        // Non bloquant : l'ouverture reste possible.
      }
    }
    if (!mounted) return;
    final route = n.route;
    if (route != null) {
      await context.push(route);
    }
    setState(() => _tick++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(notificationRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              try {
                await repo.markAllAsRead();
                ref.invalidate(unreadCountProvider);
                setState(() => _tick++);
                if (context.mounted) AppFeedback.success(context, 'Toutes les notifications sont lues.');
              } catch (e) {
                if (context.mounted) AppFeedback.error(context, e);
              }
            },
            icon: const Icon(Icons.done_all),
            label: const Text('Tout lire'),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            ChoiceChip(label: const Text('Toutes'), selected: !_unreadOnly, onSelected: (_) => setState(() => _unreadOnly = false)),
            const SizedBox(width: 8),
            ChoiceChip(label: const Text('Non lues'), selected: _unreadOnly, onSelected: (_) => setState(() => _unreadOnly = true)),
          ]),
        ),
        Expanded(
          child: PagedListView<AppNotification>(
            reloadKey: (_unreadOnly, _tick),
            fetch: (page) => repo.list(unreadOnly: _unreadOnly, page: page),
            emptyMessage: 'Aucune notification.',
            emptyIcon: Icons.notifications_none,
            itemBuilder: (context, n) => Card(
              color: n.read ? null : AppColors.primary.withValues(alpha: 0.05),
              child: ListTile(
                onTap: () => _open(n),
                leading: CircleAvatar(backgroundColor: n.color.withValues(alpha: 0.12), child: Icon(n.icon, color: n.color)),
                title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)),
                subtitle: Text('${n.message}\n${Fmt.dateTime(n.createdAt)}'),
                isThreeLine: true,
                trailing: n.read ? null : const Icon(Icons.circle, size: 10, color: AppColors.primary),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
