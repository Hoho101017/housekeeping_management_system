import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';
import 'package:housekeeping_management_system/services/notification_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

NotificationService _serviceReturning(
  Object? body, {
  void Function(http.Request)? onRequest,
}) {
  final client = SupabaseClient(
    'http://localhost',
    'test-key',
    authOptions: const AuthClientOptions(
      authFlowType: AuthFlowType.implicit,
      autoRefreshToken: false,
    ),
    httpClient: MockClient((request) async {
      onRequest?.call(request);
      return http.Response(
        jsonEncode(body),
        200,
        request: request,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  addTearDown(client.dispose);
  return NotificationService(client);
}

Map<String, dynamic> _row({
  required int id,
  required int paymentId,
  required String message,
  required String createdAt,
  required bool isRead,
}) => {
  'Notification_ID': id,
  'Payment_ID': paymentId,
  'Notification_Message': message,
  'Create_At': createdAt,
  'Is_Read': isRead,
};

final _unread = AppNotification(
  id: 1,
  paymentId: 7,
  message: 'Payment is overdue',
  createdAt: DateTime(2026, 12, 20),
  isRead: false,
);

final _read = AppNotification(
  id: 2,
  paymentId: 8,
  message: 'Older overdue payment',
  createdAt: DateTime(2026, 12, 19),
  isRead: true,
);

class _FakeNotificationService implements NotificationService {
  _FakeNotificationService(this.items);

  List<AppNotification> items;
  int overdueCount = 0;
  Object? loadError;
  final markedReadIds = <int>[];
  final scheduledUnreadCounts = <int>[];
  final shownAlertCounts = <int>[];
  int markAllReadCalls = 0;
  int initLocalCalls = 0;

  @override
  Future<int> checkOverduePayments() async => overdueCount;

  @override
  Future<List<AppNotification>> getNotifications() async {
    if (loadError != null) throw loadError!;
    return items;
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
  Future<void> initLocal() async {
    initLocalCalls++;
  }

  @override
  Future<void> showOverdueAlert(int count) async {
    shownAlertCounts.add(count);
  }

  @override
  Future<void> scheduleDailyReminder(int unreadCount) async {
    scheduledUnreadCounts.add(unreadCount);
  }
}

void main() {
  group('AppNotification', () {
    test('maps notification fields and defaults missing values', () {
      final notification = AppNotification.fromMap({
        'Notification_ID': 4,
        'Payment_ID': 12,
        'Notification_Message': null,
        'Create_At': '2026-12-21T09:30:00Z',
        'Is_Read': false,
      });

      expect(notification.id, 4);
      expect(notification.paymentId, 12);
      expect(notification.message, '');
      expect(notification.createdAt, DateTime.parse('2026-12-21T09:30:00Z'));
      expect(notification.isRead, isFalse);
    });
  });

  group('NotificationService', () {
    test('loads notifications and orders them newest first', () async {
      late http.Request request;
      final service = _serviceReturning([
        _row(
          id: 2,
          paymentId: 8,
          message: 'Newer',
          createdAt: '2026-12-21T09:00:00Z',
          isRead: false,
        ),
        _row(
          id: 1,
          paymentId: 7,
          message: 'Older',
          createdAt: '2026-12-20T09:00:00Z',
          isRead: true,
        ),
      ], onRequest: (value) => request = value);

      final notifications = await service.getNotifications();

      expect(notifications.map((item) => item.id), [2, 1]);
      expect(notifications.first.message, 'Newer');
      expect(notifications.first.isRead, isFalse);
      expect(request.url.path, endsWith('/rest/v1/Notification'));
      expect(request.url.queryParameters['order'], 'Create_At.desc.nullslast');
    });

    test('generates overdue notifications through the RPC', () async {
      late http.Request request;
      final service = _serviceReturning(
        3,
        onRequest: (value) => request = value,
      );

      expect(await service.checkOverduePayments(), 3);
      expect(request.method, 'POST');
      expect(
        request.url.path,
        endsWith('/rest/v1/rpc/generate_overdue_notifications'),
      );
    });

    test('marks one or all unread notifications as read', () async {
      final requests = <http.Request>[];
      final service = _serviceReturning(const [], onRequest: requests.add);

      await service.markAsRead(5);
      await service.markAllAsRead();

      expect(requests, hasLength(2));
      expect(requests[0].method, 'PATCH');
      expect(requests[0].url.queryParameters['Notification_ID'], 'eq.5');
      expect(jsonDecode(requests[0].body), {'Is_Read': true});
      expect(requests[1].method, 'PATCH');
      expect(requests[1].url.queryParameters['Is_Read'], 'eq.false');
      expect(jsonDecode(requests[1].body), {'Is_Read': true});
    });
  });

  group('NotificationNotifier', () {
    test('refreshes notifications and schedules the unread reminder', () async {
      final service = _FakeNotificationService([_unread, _read])
        ..overdueCount = 2;
      final container = ProviderContainer(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      container.listen(notificationProvider, (_, _) {});

      await container.read(notificationProvider.notifier).refresh();

      final state = container.read(notificationProvider);
      expect(state.items, [_unread, _read]);
      expect(state.unreadCount, 1);
      expect(state.loading, isFalse);
      expect(service.initLocalCalls, 1);
      expect(service.shownAlertCounts, [2]);
      expect(service.scheduledUnreadCounts, [1]);
    });

    test('marks one notification read and then marks all read', () async {
      final service = _FakeNotificationService([_unread, _read]);
      final container = ProviderContainer(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      container.listen(notificationProvider, (_, _) {});
      final notifier = container.read(notificationProvider.notifier);

      await notifier.markRead(_unread);
      expect(service.markedReadIds, [1]);
      expect(container.read(notificationProvider).unreadCount, 0);

      await notifier.markRead(_read);
      expect(service.markedReadIds, [1]);

      await notifier.markAllRead();
      expect(service.markAllReadCalls, 1);
      expect(container.read(notificationProvider).unreadCount, 0);
      expect(service.scheduledUnreadCounts, [0, 0]);
    });

    test('exposes an error when loading notifications fails', () async {
      final service = _FakeNotificationService([])..loadError = Exception();
      final container = ProviderContainer(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      container.listen(notificationProvider, (_, _) {});

      await container.read(notificationProvider.notifier).refresh();

      final state = container.read(notificationProvider);
      expect(state.error, 'Could not load notifications. Please try again.');
      expect(state.loading, isFalse);
      expect(service.scheduledUnreadCounts, isEmpty);
    });
  });
}
