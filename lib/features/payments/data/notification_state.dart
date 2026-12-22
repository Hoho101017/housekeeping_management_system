import 'package:housekeeping_management_system/services/notification_service.dart';

class NotificationState {
  final List<AppNotification> items;
  final bool loading;
  final String? error;
  const NotificationState({
    this.items = const [],
    this.loading = false,
    this.error,
  });

  int get unreadCount => items.where((n) => !n.isRead).length;
}
