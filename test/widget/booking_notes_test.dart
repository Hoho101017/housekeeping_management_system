import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking_repository.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_details_screen.dart';

// Fake repository to prevent actual Supabase database requests
class FakeBookingRepository extends Fake implements BookingRepository {
  int? savedBookingId;
  String? savedNotes;
  bool shouldThrowError = false;

  @override
  Future<void> updateBookingNotes({
    required int bookingId,
    required String notes,
  }) async {
    if (shouldThrowError) {
      throw Exception('Database update failed');
    }

    savedBookingId = bookingId;
    savedNotes = notes;
  }
}

// Sample booking data
Booking createSampleBooking() {
  return Booking(
    bookingId: 7,
    customerId: 3,
    paymentId: 9,
    paymentStatus: 'Paid',
    serviceDate: DateTime(2026, 12, 21),
    serviceTime: '08:00-12:00',
    servicePrice: 80.0,
    serviceAddress: 'Taman A',
    additionalNotes: null,
    customerName: 'Winnie',
    customerPhone: '0123456789',
  );
}

// Helper function to scroll to the notes field and enter text
// Helper function to scroll to the notes field and enter text
Future<void> enterBookingNotes(
    WidgetTester tester,
    String notes,
    ) async {
  final listView = find.byType(ListView);
  final notesField = find.byType(TextField);

  // Verify that the ListView exists
  expect(listView, findsOneWidget);

  // Scroll down to make the Additional Notes field visible
  for (int i = 0; i < 10; i++) {
    if (notesField.evaluate().isNotEmpty) {
      break;
    }

    await tester.drag(
      listView,
      const Offset(0, -400),
    );

    await tester.pumpAndSettle();
  }

  // Verify that the notes field exists
  expect(notesField, findsOneWidget);

  // Enter booking notes
  await tester.enterText(notesField, notes);
}

void main() {
  group('FR-06: Add Booking Notes', () {
    testWidgets(
      'saves additional booking notes successfully',
          (WidgetTester tester) async {
        // Arrange
        final fakeRepository = FakeBookingRepository();
        final booking = createSampleBooking();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              bookingRepositoryProvider.overrideWithValue(fakeRepository),
            ],
            child: MaterialApp(
              home: BookingDetailsScreen(booking: booking),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Act: Enter additional notes
        await enterBookingNotes(
          tester,
          '  Please bring cleaning equipment.  ',
        );

        await tester.tap(find.text('Save Notes'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Assert: Verify correct booking ID and trimmed notes
        expect(fakeRepository.savedBookingId, 7);
        expect(
          fakeRepository.savedNotes,
          'Please bring cleaning equipment.',
        );

        // Verify success message
        expect(
          find.text('Notes updated successfully!'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'displays an error when saving notes fails',
          (WidgetTester tester) async {
        // Arrange
        final fakeRepository = FakeBookingRepository();
        fakeRepository.shouldThrowError = true;

        final booking = createSampleBooking();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              bookingRepositoryProvider.overrideWithValue(fakeRepository),
            ],
            child: MaterialApp(
              home: BookingDetailsScreen(booking: booking),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Act: Enter notes and simulate database failure
        await enterBookingNotes(
          tester,
          'Updated booking instructions',
        );

        await tester.tap(find.text('Save Notes'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Assert: Verify error message
        expect(
          find.textContaining('Unable to update notes:'),
          findsOneWidget,
        );
      },
    );
  });
}
