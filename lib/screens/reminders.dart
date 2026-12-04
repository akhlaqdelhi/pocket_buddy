import 'package:material_ui/material_ui.dart';

import '../services/reminder_service.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.repository});

  final ReminderRepository repository;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: StreamBuilder<List<ReminderNotification>>(
      stream: repository.notifications(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Unable to load notifications.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.requireData;
        if (items.isEmpty) {
          return const Center(child: Text('No notifications yet.'));
        }
        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return ListTile(
              leading: Icon(
                item.read ? Icons.notifications_none : Icons.notifications,
              ),
              title: Text(item.message),
              subtitle: Text('${item.createdAt.toLocal()}'.split('.').first),
              trailing: item.read ? null : const Text('Unread'),
              onTap: item.read
                  ? null
                  : () async {
                      try {
                        await repository.markRead(item.id);
                      } catch (error, stack) {
                        debugPrint('Marking notification read failed: $error');
                        debugPrintStack(stackTrace: stack);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Unable to mark notification read.'),
                          ),
                        );
                      }
                    },
            );
          },
        );
      },
    ),
  );
}

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key, required this.repository});

  final ReminderRepository repository;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bills')),
    body: StreamBuilder<List<BillOccurrence>>(
      stream: repository.bills(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Unable to load bills.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final bills = snapshot.requireData;
        if (bills.isEmpty) {
          return const Center(child: Text('No bill occurrences yet.'));
        }
        return ListView.builder(
          itemCount: bills.length,
          itemBuilder: (context, index) {
            final bill = bills[index];
            return ListTile(
              title: Text(bill.billerName),
              subtitle: Text('Due ${bill.dueDate} - ${bill.status}'),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await repository.setPaid(
                      bill.id,
                      paid: bill.status != 'paid',
                    );
                  } catch (error, stack) {
                    debugPrint('Updating bill failed: $error');
                    debugPrintStack(stackTrace: stack);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Unable to update bill.')),
                    );
                  }
                },
                child: Text(
                  bill.status == 'paid' ? 'Mark unpaid' : 'Mark paid',
                ),
              ),
            );
          },
        );
      },
    ),
  );
}
