import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_details_screen.dart';

void main() {
  testWidgets('shows booking, customer, payment and worker details', (
    tester,
  ) async {
    final booking = Booking(
      bookingId: 2,
      customerId: 3,
      paymentId: 4,
      paymentStatus: 'Unpaid',
      serviceDate: DateTime(2026, 12, 21),
      serviceTime: '13:00-17:00',
      servicePrice: 120,
      serviceAddress: 'Taman Melati',
      additionalNotes: 'Use side gate',
      customerName: 'Winnie',
      customerPhone: '0123456789',
      workerNames: const ['Aina'],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: BookingDetailsScreen(booking: booking)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Booking Details'), findsOneWidget);
    expect(find.text('Afternoon Session'), findsOneWidget);
    expect(find.text('Winnie'), findsOneWidget);
    expect(find.text('Taman Melati'), findsOneWidget);
    expect(find.text('RM 120.00'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('Aina'), findsOneWidget);
  });
}
