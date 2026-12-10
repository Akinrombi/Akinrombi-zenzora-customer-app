import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/customer_data_service.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: StreamBuilder<List<Map<String, dynamic>>>(
      stream: CustomerDataService.watchNotifications(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Notifications could not load: ${snapshot.error}'));
        }
        final rows = snapshot.data ?? const [];
        if (rows.isEmpty) {
          return const Center(child: Text('You are all caught up. No notifications yet.'));
        }
        final unread = rows.where((n) => n['is_read'] != true).length;
        return Column(children: [
          if (unread > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('$unread unread update${unread == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.labelLarge),
              ),
            ),
          Expanded(child: ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final n = rows[i];
              final isRead = n['is_read'] == true;
              final orderId = n['related_order_id']?.toString();
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: isRead
                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                    : Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(isRead ? Icons.notifications_none : Icons.notifications_active),
                ),
                title: Text(n['title']?.toString() ?? 'Zenzora update',
                  style: TextStyle(fontWeight: isRead ? FontWeight.w500 : FontWeight.w800)),
                subtitle: Text(n['message']?.toString() ?? ''),
                trailing: isRead ? null : Icon(Icons.circle, size: 9, color: Theme.of(context).colorScheme.primary),
                onTap: () async {
                  await CustomerDataService.markNotificationRead(n['id'].toString());
                  if (!mounted) return;
                  if (orderId != null && orderId.isNotEmpty) context.push('/order/$orderId');
                  setState(() {});
                },
              );
            },
          )),
        ]);
      },
    ),
  );
}
