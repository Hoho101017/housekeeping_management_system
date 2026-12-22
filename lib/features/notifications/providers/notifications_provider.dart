import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:housekeeping_management_system/services/notification_service.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:housekeeping_management_system/features/notifications/data/notification_state.dart';

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(Supabase.instance.client),
);

class NotificationNotifier extends Notifier<NotificationState> {
  @override
  NotificationState build() => const NotificationState();

  NotificationService get _service => ref.read(notificationServiceProvider);

  /// Check for new overdue payments, then reload the list.
  Future<void> refresh() async {
    state = NotificationState(items: state.items, loading: true);
    int created = 0;
    try {
      try {
        created = await _service.checkOverduePayments();
      } catch (e) {
        debugPrint('Overdue check failed: $e');
      }
      state = NotificationState(items: await _service.getNotifications());
    } catch (e, st) {
      debugPrint('Load notifications failed: $e\n$st');
      state = NotificationState(
        items: state.items,
        error: 'Could not load notifications. Please try again.',
      );
      return;
    }

    // A failure here (permission denied, web) must not break the page
    try {
      await _service.initLocal();
      if (created > 0) await _service.showOverdueAlert(created);
      await _service.scheduleDailyReminder(state.unreadCount);
    } catch (e) {
      debugPrint('Local notification failed: $e');
    }
  }

  Future<void> markRead(AppNotification n) async {
    if (n.isRead) return;
    await _service.markAsRead(n.id);
    state = NotificationState(items: await _service.getNotifications());
    await _service.scheduleDailyReminder(state.unreadCount);
  }

  Future<void> markAllRead() async {
    await _service.markAllAsRead();
    state = NotificationState(items: await _service.getNotifications());
    await _service.scheduleDailyReminder(state.unreadCount);
  }
}

final notificationProvider =
    NotifierProvider<NotificationNotifier, NotificationState>(
      NotificationNotifier.new,
    );
