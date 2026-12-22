import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_schedule_screen.dart';

void main() {
  testWidgets(
    'displays booking information in timetable',
        (WidgetTester tester) async {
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

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bookingProvider.overrideWith(
                  (ref) async => [booking],
            ),
          ],
          child: const MaterialApp(
            home: BookingTimetableScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Booking Schedule'), findsOneWidget);
      expect(find.text('Morning Session'), findsOneWidget);
      expect(find.text('Winnie'), findsOneWidget);
    },
  );
}
