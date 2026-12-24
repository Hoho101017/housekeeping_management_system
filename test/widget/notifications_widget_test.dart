import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/notifications/presentation/notifications_page.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';
import 'package:housekeeping_management_system/services/notification_service.dart';

class _FakeNotificationService implements NotificationService {
  _FakeNotificationService(this.items);

  List<AppNotification> items;
  Completer<List<AppNotification>>? loadCompleter;
  int markAllReadCalls = 0;
  final markedReadIds = <int>[];
  final scheduledUnreadCounts = <int>[];

  @override
  Future<int> checkOverduePayments() async => 0;

  @override
  Future<List<AppNotification>> getNotifications() {
    return loadCompleter?.future ?? Future.value(items);
  }

  @override
  Future<void> markAsRead(int id) async {
    markedReadIds.add(id);
    items = items
        .map(
          (item) => item.id == id
              ? AppNotification(
                  id: item.id,
                  paymentId: item.paymentId,
                  message: item.message,
                  createdAt: item.createdAt,
                  isRead: true,
                )
              : item,
        )
        .toList();
  }

  @override
  Future<void> markAllAsRead() async {
    markAllReadCalls++;
    items = items
        .map(
          (item) => AppNotification(
            id: item.id,
            paymentId: item.paymentId,
            message: item.message,
            createdAt: item.createdAt,
            isRead: true,
          ),
        )
        .toList();
  }

  @override
  Future<void> initLocal() async {}

  @override
  Future<void> showOverdueAlert(int count) async {}

  @override
  Future<void> scheduleDailyReminder(int unreadCount) async {
    scheduledUnreadCounts.add(unreadCount);
  }
}

final _notifications = [
  AppNotification(
    id: 1,
    paymentId: 7,
    message: 'Aina has an overdue payment',
    createdAt: DateTime(2026, 12, 21),
    isRead: false,
  ),
  AppNotification(
    id: 2,
    paymentId: 8,
    message: 'Bala has an overdue payment',
    createdAt: DateTime(2026, 12, 20),
    isRead: true,
  ),
];

Future<void> _pumpPage(
  WidgetTester tester,
  _FakeNotificationService service, {
  bool bookingNotFound = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        notificationServiceProvider.overrideWithValue(service),
        if (bookingNotFound)
          bookingProvider.overrideWith((ref) async => <Booking>[]),
      ],
      child: const MaterialApp(home: NotificationsPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows unread and read overdue notifications', (tester) async {
    await _pumpPage(tester, _FakeNotificationService(_notifications));

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.textContaining('Aina has an overdue payment'), findsOneWidget);
    expect(find.textContaining('Bala has an overdue payment'), findsOneWidget);
    expect(find.textContaining('21/12/2026'), findsOneWidget);
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.text('Mark all as read'), findsOneWidget);
  });

  testWidgets('shows a loading indicator while notifications load', (
    tester,
  ) async {
    final service = _FakeNotificationService([])
      ..loadCompleter = Completer<List<AppNotification>>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(home: NotificationsPage()),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    service.loadCompleter!.complete(_notifications);
    await tester.pumpAndSettle();
    expect(find.textContaining('Aina has an overdue payment'), findsOneWidget);
  });

  testWidgets('marks all notifications read and disables the action', (
    tester,
  ) async {
    final service = _FakeNotificationService(_notifications);
    await _pumpPage(tester, service);

    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();

    expect(service.markAllReadCalls, 1);
    expect(find.byIcon(Icons.circle), findsNothing);
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Mark all as read'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('shows a message when a notification has no booking', (
    tester,
  ) async {
    final service = _FakeNotificationService([_notifications.first]);
    await _pumpPage(tester, service, bookingNotFound: true);

    await tester.tap(find.textContaining('Aina has an overdue payment'));
    await tester.pumpAndSettle();

    expect(find.text('Booking not found'), findsOneWidget);
    expect(service.markedReadIds, isEmpty);
  });

  testWidgets('shows an empty state when there are no notifications', (
    tester,
  ) async {
    await _pumpPage(tester, _FakeNotificationService([]));

    expect(find.text('No notifications'), findsOneWidget);
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Mark all as read'),
    );
    expect(button.onPressed, isNull);
  });
}
