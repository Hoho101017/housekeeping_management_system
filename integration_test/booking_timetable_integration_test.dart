import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_schedule_screen.dart';

// Adjust this import if your fake repository is stored elsewhere.
import 'helpers/fake_booking_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('FR-04: Booking Timetable Integration Tests', () {
    // ============================================================
    // IT-FR04-TT-01: Display booking information in timetable
    // ============================================================

    testWidgets('IT-FR04-TT-01: Display booking information in timetable', (
      WidgetTester tester,
    ) async {
      final repository = FakeBookingRepository();

      // Arrange: Add a sample booking.
      final booking = Booking(
        bookingId: 7,
        customerId: 3,
        paymentId: 9,
        paymentStatus: 'Paid',
        serviceDate: DateTime.now(),
        serviceTime: '08:00-12:00',
        servicePrice: 80.0,
        serviceAddress: 'Taman A',
        customerName: 'Winnie',
        customerPhone: '012',
      );

      repository.bookings.add(booking);

      // Act: Open the actual timetable screen.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [bookingRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(home: BookingTimetableScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Assert: Timetable is displayed.
      expect(find.text('Booking Schedule'), findsOneWidget);

      expect(find.text('Morning Session'), findsOneWidget);

      // Assert: Booking information is displayed.
      expect(find.text('Winnie'), findsOneWidget);

      expect(find.text('Taman A'), findsOneWidget);

      // Confirm that the repository supplied the booking.
      expect(repository.bookings.length, 1);

      expect(repository.bookings.first.bookingId, 7);

      debugPrint('IT-FR04-TT-01 passed: Booking displayed successfully.');
    });

    // ============================================================
    // IT-FR04-TT-02: Display multiple bookings
    // ============================================================

    testWidgets('IT-FR04-TT-02: Display multiple bookings in timetable', (
      WidgetTester tester,
    ) async {
      final repository = FakeBookingRepository();

      final today = DateTime.now();

      repository.bookings.addAll([
        Booking(
          bookingId: 1,
          customerId: 1,
          paymentId: 101,
          paymentStatus: 'Paid',
          serviceDate: today,
          serviceTime: '08:00-12:00',
          servicePrice: 80.0,
          serviceAddress: 'Taman A',
          customerName: 'Winnie',
          customerPhone: '012',
        ),
        Booking(
          bookingId: 2,
          customerId: 2,
          paymentId: 102,
          paymentStatus: 'Unpaid',
          serviceDate: today,
          serviceTime: '13:00-17:00',
          servicePrice: 100.0,
          serviceAddress: 'Taman B',
          customerName: 'Alice',
          customerPhone: '013',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bookingRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(home: BookingTimetableScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Booking Schedule'), findsOneWidget);

      expect(find.text('Winnie'), findsOneWidget);

      expect(find.text('Alice'), findsOneWidget);

      expect(repository.bookings.length, 2);

      debugPrint('IT-FR04-TT-02 passed: Multiple bookings displayed.');
    });

    // ============================================================
    // IT-FR04-TT-03: Display empty timetable
    // ============================================================

    testWidgets('IT-FR04-TT-03: Display timetable when there are no bookings', (
      WidgetTester tester,
    ) async {
      final repository = FakeBookingRepository();

      // No bookings are added.

      await tester.pumpWidget(
        ProviderScope(
          overrides: [bookingRepositoryProvider.overrideWithValue(repository)],
          child: const MaterialApp(home: BookingTimetableScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Booking Schedule'), findsOneWidget);

      expect(repository.bookings, isEmpty);

      expect(find.text('Winnie'), findsNothing);

      debugPrint('IT-FR04-TT-03 passed: Empty timetable displayed.');
    });

    // ============================================================
    // IT-FR04-TT-04: Handle booking loading failure
    // ============================================================

    testWidgets('IT-FR04-TT-04: Handle booking loading failure', (
      WidgetTester tester,
    ) async {
      final repository = FakeBookingRepository();

      // Build the screen with a provider that throws an error.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bookingRepositoryProvider.overrideWithValue(repository),

            bookingProvider.overrideWith((ref) async {
              throw Exception('Unable to load bookings');
            }),
          ],
          child: const MaterialApp(home: BookingTimetableScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Verify that the application remains mounted.
      expect(find.byType(BookingTimetableScreen), findsOneWidget);

      debugPrint('IT-FR04-TT-04 passed: Loading error handled.');
    });
  });
}
