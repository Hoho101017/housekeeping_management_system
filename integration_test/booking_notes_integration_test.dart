
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_details_screen.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';

import 'helpers/fake_booking_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeBookingRepository repository;
  late Booking booking;

  setUp(() {
    repository = FakeBookingRepository();

    booking = Booking(
      bookingId: 7,
      customerId: 1,
      paymentId: 100,
      paymentStatus: 'Unpaid',
      serviceDate: DateTime(2027, 1, 4),
      serviceTime: '08:00-12:00',
      servicePrice: 80,
      serviceAddress: 'Kuching, Sarawak',
      customerName: 'Test Customer',
      customerPhone: '0123456789',
      additionalNotes: 'Original notes',
    );

    repository.bookings.add(booking);
  });

  group('FR-06: Booking Notes Integration Tests', () {
    // IT-FR06-01: Add and retrieve booking notes.
    testWidgets('IT-FR06-01: Add and retrieve booking notes', (
        tester,
        ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bookingRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: BookingDetailsScreen(booking: booking),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify that the booking details screen is displayed.
      expect(find.text('Booking Details'), findsOneWidget);
      expect(find.text('Additional Notes'), findsOneWidget);

      // Locate the notes text field.
      final notesField = find.byType(TextField);
      expect(notesField, findsOneWidget);

      // Enter updated booking notes.
      const updatedNotes =
          'Please clean the kitchen and living room.';

      await tester.enterText(notesField, updatedNotes);
      await tester.pumpAndSettle();

      // Locate the Save Notes button.
      final saveNotesButton = find.text('Save Notes');

      // Scroll the ListView until the button becomes visible.
      await tester.scrollUntilVisible(
        saveNotesButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.ensureVisible(saveNotesButton);
      await tester.pumpAndSettle();

      expect(saveNotesButton, findsOneWidget);

      // Tap Save Notes.
      await tester.tap(saveNotesButton);
      await tester.pumpAndSettle();

      // Verify that the repository received the update.
      expect(repository.updateNotesCalls, 1);
      expect(repository.lastSavedNotes, updatedNotes);

      // Verify that the updated booking is stored in the repository.
      final updatedBooking = repository.bookings.firstWhere(
            (item) => item.bookingId == booking.bookingId,
      );

      expect(updatedBooking.additionalNotes, updatedNotes);

      // Verify the success message.
      expect(
        find.text('Notes updated successfully!'),
        findsOneWidget,
      );
    });

    // IT-FR06-02: Display an error when notes cannot be saved.
    testWidgets(
      'IT-FR06-02: Display an error when notes cannot be saved',
          (tester) async {
        // Configure the fake repository to simulate a failure.
        repository.failNotes = true;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              bookingRepositoryProvider.overrideWithValue(repository),
            ],
            child: MaterialApp(
              home: BookingDetailsScreen(booking: booking),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Verify that the booking details screen is displayed.
        expect(find.text('Booking Details'), findsOneWidget);

        // Locate the notes text field.
        final notesField = find.byType(TextField);
        expect(notesField, findsOneWidget);

        // Enter new notes.
        await tester.enterText(notesField, 'Updated notes');
        await tester.pumpAndSettle();

        // Locate and scroll to the Save Notes button.
        final saveNotesButton = find.text('Save Notes');

        await tester.scrollUntilVisible(
          saveNotesButton,
          300,
          scrollable: find.byType(Scrollable).first,
        );

        await tester.ensureVisible(saveNotesButton);
        await tester.pumpAndSettle();

        expect(saveNotesButton, findsOneWidget);

        // Tap Save Notes.
        await tester.tap(saveNotesButton);
        await tester.pumpAndSettle();

        // Verify that the error message is displayed.
        expect(
          find.textContaining('Unable to update notes:'),
          findsOneWidget,
        );

        // Verify that the fake repository recorded the expected result.
        expect(repository.updateNotesCalls, 0);
      },
    );
  });
}
