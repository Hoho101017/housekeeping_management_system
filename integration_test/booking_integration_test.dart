import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/create_booking_screen.dart';

import 'helpers/fake_booking_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('FR-04: Booking Integration Tests', () {

    // ============================================================
    // IT-FR04-01: Create a booking successfully
    // ============================================================

    test('IT-FR04-01: Create a booking successfully', () async {
      final repository = FakeBookingRepository();

      final paymentId = await repository.createPayment(
        paymentStatus: 'Unpaid',
      );

      final bookingId = await repository.createBooking(
        customerId: 1,
        paymentId: paymentId,
        serviceDate: DateTime(2027, 1, 4),
        serviceTime: '08:00-12:00',
        servicePrice: 80,
        serviceAddress: 'Kuching, Sarawak',
        additionalNotes: 'Clean the kitchen',
      );

      final result = await repository.getBookings();

      expect(result, hasLength(1));
      expect(result.first.bookingId, bookingId);
      expect(result.first.customerId, 1);
      expect(result.first.servicePrice, 80);
      expect(result.first.serviceTime, '08:00-12:00');
      expect(result.first.additionalNotes, 'Clean the kitchen');

      expect(repository.createPaymentCalls, 1);
      expect(repository.createBookingAttempts, 1);
      expect(repository.createBookingCalls, 1);
    });

    // ============================================================
    // IT-FR04-02: Update an existing booking
    // ============================================================

    test('IT-FR04-02: Update an existing booking', () async {
      final repository = FakeBookingRepository();

      final paymentId = await repository.createPayment(
        paymentStatus: 'Unpaid',
      );

      final id = await repository.createBooking(
        customerId: 1,
        paymentId: paymentId,
        serviceDate: DateTime(2027, 1, 4),
        serviceTime: '08:00-12:00',
        servicePrice: 80,
        serviceAddress: 'Old Address',
      );

      await repository.updateBooking(
        bookingId: id,
        customerId: 1,
        serviceDate: DateTime(2027, 1, 5),
        serviceTime: '13:00-17:00',
        servicePrice: 100,
        serviceAddress: 'New Address',
        additionalNotes: 'Updated booking',
      );

      final updated = (await repository.getBookings()).first;

      expect(updated.serviceDate, DateTime(2027, 1, 5));
      expect(updated.serviceTime, '13:00-17:00');
      expect(updated.servicePrice, 100);
      expect(updated.serviceAddress, 'New Address');
      expect(updated.additionalNotes, 'Updated booking');

      expect(repository.updateBookingCalls, 1);
    });

    // ============================================================
    // IT-FR04-03: Cancel an existing booking
    // ============================================================

    test('IT-FR04-03: Cancel an existing booking', () async {
      final repository = FakeBookingRepository();

      final paymentId = await repository.createPayment(
        paymentStatus: 'Unpaid',
      );

      final id = await repository.createBooking(
        customerId: 1,
        paymentId: paymentId,
        serviceDate: DateTime(2027, 1, 4),
        serviceTime: '08:00-12:00',
        servicePrice: 80,
        serviceAddress: 'Kuching',
      );

      await repository.cancelBooking(id);

      expect(await repository.getBookings(), isEmpty);
      expect(repository.cancelBookingCalls, 1);
    });

    // ============================================================
    // IT-FR04-04: Handle booking creation failure
    // ============================================================

    test('IT-FR04-04: Handle booking creation failure', () async {
      final repository = FakeBookingRepository();

      repository.failCreate = true;

      final paymentId = await repository.createPayment(
        paymentStatus: 'Unpaid',
      );

      await expectLater(
        repository.createBooking(
          customerId: 1,
          paymentId: paymentId,
          serviceDate: DateTime(2027, 1, 4),
          serviceTime: '08:00-12:00',
          servicePrice: 80,
          serviceAddress: 'Kuching',
        ),
        throwsException,
      );

      expect(repository.bookings, isEmpty);
      expect(repository.createBookingAttempts, 1);
      expect(repository.createBookingCalls, 0);
    });

    // ============================================================
    // IT-FR04-05: Create booking through actual booking form
    // ============================================================

    testWidgets(
      'IT-FR04-05: Create booking through the actual booking form',
          (WidgetTester tester) async {
        // Temporarily filter the known ListTile warning.
        final originalOnError = FlutterError.onError;

        FlutterError.onError = (FlutterErrorDetails details) {
          final message = details.exceptionAsString();

          if (message.contains(
            'ListTile background color or ink splashes may be invisible',
          )) {
            return;
          }

          originalOnError?.call(details);
        };

        try {
          final repository = FakeBookingRepository();

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                bookingRepositoryProvider.overrideWithValue(repository),
                customerProvider.overrideWith(
                      (ref) async => repository.customers,
                ),
                workerProvider.overrideWith(
                      (ref) async => repository.workers,
                ),
              ],
              child: MaterialApp(
                home: CreateBookingScreen(),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // STEP 1: Enter customer name.
          final customerField = find.byType(TextFormField).first;

          await tester.tap(customerField);
          await tester.enterText(
            customerField,
            'Test Customer',
          );

          await tester.pumpAndSettle();

          // STEP 2: Select customer from autocomplete.
          final customerOption = find.text('Test Customer').last;

          await tester.tap(customerOption);
          await tester.pumpAndSettle();

          // STEP 3: Locate booking form.
          final bookingList = find.byType(ListView).first;

          // STEP 4: Verify automatically populated customer address.
          String addressValue = '';

          for (int i = 0; i < 8; i++) {
            final fields = tester.widgetList<TextFormField>(
              find.byType(TextFormField),
            );

            addressValue = fields
                .map((field) => field.controller?.text ?? '')
                .firstWhere(
                  (value) => value == 'Kuching, Sarawak',
              orElse: () => '',
            );

            if (addressValue.isNotEmpty) {
              break;
            }

            await tester.drag(
              bookingList,
              const Offset(0, -400),
            );

            await tester.pumpAndSettle();
          }

          expect(
            addressValue,
            'Kuching, Sarawak',
            reason: 'Customer address should be filled automatically.',
          );

          // STEP 5: Find the submit button inside the ListView.
          final createButton = find.descendant(
            of: bookingList,
            matching: find.text('Create Booking'),
          );

          // Scroll until the actual form button is built.
          for (int i = 0;
          i < 12 && createButton.evaluate().isEmpty;
          i++) {
            await tester.drag(
              bookingList,
              const Offset(0, -400),
            );

            await tester.pumpAndSettle();
          }

          expect(
            createButton,
            findsOneWidget,
            reason: 'Create Booking button should exist inside the form.',
          );

          // STEP 6: Make the submit button visible.
          await tester.ensureVisible(createButton);
          await tester.pumpAndSettle();

          // STEP 7: Tap the actual submit button once.
          await tester.tap(createButton);

          await tester.pumpAndSettle();

          // Allow asynchronous operations to finish.
          await tester.pump(const Duration(seconds: 2));
          await tester.pumpAndSettle();

          // STEP 8: Verify repository calls.
          expect(
            repository.createPaymentCalls,
            1,
            reason: 'Payment creation should be called once.',
          );

          expect(
            repository.createBookingAttempts,
            1,
            reason: 'Booking creation should be attempted once.',
          );

          expect(
            repository.createBookingCalls,
            1,
            reason: 'Booking should be created successfully.',
          );

          expect(repository.bookings.length, 1);

          // STEP 9: Verify saved booking details.
          final savedBooking = repository.bookings.first;

          expect(savedBooking.customerId, 1);
          expect(savedBooking.customerName, 'Test Customer');

          expect(
            savedBooking.serviceAddress,
            'Kuching, Sarawak',
          );
        } finally {
          // Restore the original Flutter error handler.
          FlutterError.onError = originalOnError;
        }
      },
    );
  });
}
