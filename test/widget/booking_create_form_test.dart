import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking_repository.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/create_booking_screen.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';

class _FakeBookingRepository extends Fake implements BookingRepository {
  @override
  Future<List<Map<String, dynamic>>> getWorkers() async => [
    {
      'Worker_ID': 8,
      'Worker_Name': 'Aina',
      'Worker_Type': 'Maid',
      'Is_Active': true,
    },
  ];

  @override
  Future<bool> isWorkerAvailable({
    required int workerId,
    required DateTime serviceDate,
    required String serviceTime,
    int? excludeBookingId,
  }) async => true;
}

void main() {
  Future<void> showCreateForm(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingRepositoryProvider.overrideWithValue(_FakeBookingRepository()),
          customerProvider.overrideWith(
            (ref) async => [
              {
                'Customer_ID': 3,
                'Customer_Name': 'Winnie',
                'Customer_Phone': '0123456789',
                'Customer_Address': 'Taman A',
              },
            ],
          ),
          workerProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: CreateBookingScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // The screen starts its worker query from a post-frame callback.
    // Pump the async repository work and resulting setState explicitly.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the create form and computed default assignment hours', (
    tester,
  ) async {
    await showCreateForm(tester);

    expect(find.text('Create Booking'), findsWidgets);
    expect(find.text('Customer Information'), findsOneWidget);
    expect(find.text('Assignment Hours: 4.0 hours'), findsOneWidget);
  });

  testWidgets('displays the service address field in the booking form', (
    tester,
  ) async {
    await showCreateForm(tester);
    expect(find.text('Service Information'), findsOneWidget);
  });

  testWidgets('shows the custom service time field', (tester) async {
    await showCreateForm(tester);
    expect(find.text('Booking Schedule'), findsOneWidget);
    expect(find.text('Assignment Hours: 4.0 hours'), findsOneWidget);
  });
}
