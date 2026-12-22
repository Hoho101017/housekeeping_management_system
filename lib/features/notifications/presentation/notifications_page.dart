import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:housekeeping_management_system/features/notifications/data/notification_state.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/payments/presentation/payment_tracking_page.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(notificationProvider.notifier).refresh());
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationProvider);
    final notifier = ref.read(notificationProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.secondaryYellow,
              disabledForegroundColor: Colors.white70,
            ),
            onPressed: state.unreadCount == 0 ? null : notifier.markAllRead,
            child: const Text('Mark all as read'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: notifier.refresh,
        child: _buildBody(state, notifier),
      ),
    );
  }

  Widget _buildBody(NotificationState state, NotificationNotifier notifier) {
    if (state.loading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.items.isEmpty) {
      // ListView so pull-to-refresh still works on an empty screen
      return ListView(
        children: const [
          SizedBox(height: 160),
          Center(child: Text('No notifications')),
        ],
      );
    }
    return ListView.separated(
      itemCount: state.items.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final n = state.items[i];
        return ListTile(
          leading: Icon(
            Icons.warning_amber_rounded,
            color: n.isRead ? null : Theme.of(context).colorScheme.error,
          ),
          title: Text(
            'Overdue payment',
            style: TextStyle(
              fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold,
            ),
          ),
          subtitle: Text('${n.message}\n${_fmt(n.createdAt)}'),
          isThreeLine: true,
          trailing: n.isRead ? null : const Icon(Icons.circle, size: 10),

          onTap: () async {
            final bookings = await ref.read(bookingProvider.future);

            Booking? booking;
            for (final item in bookings) {
              if (item.paymentId == n.paymentId) {
                booking = item;
                break;
              }
            }

            if (!context.mounted) return;

            if (booking == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Booking not found')),
              );
              return;
            }

            await notifier.markRead(n);
            if (!context.mounted) return;

            await Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    PaymentTrackingPage(bookingId: booking!.bookingId),
              ),
            );
          },
        );
      },
    );
  }
}
