import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/data/auto_scheduling.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';

import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_detail.dart';

import 'helpers/fake_auto_scheduling_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const testCustomer = CustomerDetail(
    id: 1,
    name: 'Test Customer',
    phone: '012-3456789',
    address: 'Kuching, Sarawak',
    type: CustomerType.regular,
    serviceFrequency: 'Weekly',
    preferredDay: 'Monday',
    preferredTime: '08:00-12:00',
    specialRequest: 'General housekeeping',
    defaultPrice: 80.0,
  );

  late FakeAutoSchedulingService fakeService;

  Future<void> launchCustomerProfile(
    WidgetTester tester, {
    String? activeScheduleId,
    bool failActivation = false,
    bool failDeactivation = false,
  }) async {
    fakeService = FakeAutoSchedulingService();

    fakeService.activeScheduleId = activeScheduleId;
    fakeService.failActivation = failActivation;
    fakeService.failDeactivation = failDeactivation;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerDetailProvider.overrideWith(
            (ref, customerId) async => testCustomer,
          ),

          // Prevent bookingProvider from accessing Supabase.
          bookingProvider.overrideWith((ref) async => <Booking>[]),

          // Inject the fake auto-scheduling service.
          autoSchedulingServiceProvider.overrideWith((ref) => fakeService),
        ],
        child: const MaterialApp(
          home: CustomerProfileDetailsPage(customerId: 1),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  group('Auto Scheduling Integration Tests', () {
    testWidgets(
      'IT-AS-01: Display regular customer profile and Activate button',
      (tester) async {
        await launchCustomerProfile(tester);

        expect(find.text('Test Customer'), findsOneWidget);
        expect(find.text('Activate'), findsOneWidget);

        expect(fakeService.statusCalls, 1);
        expect(fakeService.activationCalls, 0);
      },
    );

    testWidgets('IT-AS-02: Activate automatic scheduling successfully', (
      tester,
    ) async {
      await launchCustomerProfile(tester);

      expect(find.text('Activate'), findsOneWidget);

      await tester.tap(find.text('Activate'));
      await tester.pumpAndSettle();

      // Confirm the date picker.
      expect(find.byType(DatePickerDialog), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(fakeService.activationCalls, 1);
      expect(fakeService.lastCustomerId, 1);
      expect(fakeService.lastStartDate, isNotNull);

      expect(find.text('Deactivate'), findsOneWidget);

      expect(
        find.textContaining('Auto scheduling activated successfully!'),
        findsOneWidget,
      );
    });

    testWidgets('IT-AS-03: Handle automatic scheduling activation failure', (
      tester,
    ) async {
      await launchCustomerProfile(tester, failActivation: true);

      await tester.tap(find.text('Activate'));
      await tester.pumpAndSettle();

      expect(find.byType(DatePickerDialog), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(fakeService.activationCalls, 1);

      expect(
        find.textContaining('Unable to activate auto scheduling:'),
        findsOneWidget,
      );

      // Activation failed, so the button remains available.
      expect(find.text('Activate'), findsOneWidget);
    });

    testWidgets('IT-AS-04: Cancel automatic scheduling deactivation', (
      tester,
    ) async {
      await launchCustomerProfile(tester, activeScheduleId: 'AS1');

      expect(find.text('Deactivate'), findsOneWidget);

      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();

      expect(find.text('Deactivate Auto Scheduling'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(fakeService.deactivationCalls, 0);

      // Schedule remains active.
      expect(find.text('Deactivate'), findsOneWidget);
    });

    testWidgets('IT-AS-05: Deactivate automatic scheduling successfully', (
      tester,
    ) async {
      await launchCustomerProfile(tester, activeScheduleId: 'AS1');

      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();

      expect(find.text('Deactivate Auto Scheduling'), findsOneWidget);

      await tester.tap(find.text('Deactivate').last);
      await tester.pumpAndSettle();

      expect(fakeService.deactivationCalls, 1);
      expect(fakeService.lastDeactivatedScheduleId, 'AS1');

      expect(find.text('Activate'), findsOneWidget);

      expect(
        find.textContaining('Auto scheduling deactivated successfully.'),
        findsOneWidget,
      );
    });

    testWidgets('IT-AS-06: Handle automatic scheduling deactivation failure', (
      tester,
    ) async {
      await launchCustomerProfile(
        tester,
        activeScheduleId: 'AS1',
        failDeactivation: true,
      );

      await tester.tap(find.text('Deactivate'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Deactivate').last);
      await tester.pumpAndSettle();

      expect(fakeService.deactivationCalls, 1);

      expect(
        find.textContaining('Unable to deactivate auto scheduling:'),
        findsOneWidget,
      );

      // The schedule remains active after the failed operation.
      expect(find.text('Deactivate'), findsOneWidget);
    });
  });
}
