import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/payments/data/payment_repository.dart';
import 'package:housekeeping_management_system/features/payments/presentation/payment_tracking_page.dart';
import 'package:housekeeping_management_system/features/payments/providers/payment_provider.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';

class _FakePaymentRepository implements PaymentRepository {
  _FakePaymentRepository(this.payments);

  List<PaymentRecord> payments;
  String? searchedCustomer;
  String? searchedBookingId;
  int? paidBookingId;
  String? paidPaymentMethod;
  int? updatedBookingId;
  bool? updatedIsPaid;

  @override
  Future<List<PaymentRecord>> getPayments({
    DateTime? date,
    String? customerName,
    String? bookingId,
  }) async {
    searchedCustomer = customerName;
    searchedBookingId = bookingId;
    return payments.where((payment) {
      if (customerName != null &&
          !payment.customerName.toLowerCase().contains(
            customerName.toLowerCase(),
          )) {
        return false;
      }
      if (bookingId != null && payment.bookingId.toString() != bookingId) {
        return false;
      }
      if (date != null &&
          (payment.serviceDate.year != date.year ||
              payment.serviceDate.month != date.month ||
              payment.serviceDate.day != date.day)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<void> markPaid({
    required int bookingId,
    required String paymentMethod,
  }) async {
    paidBookingId = bookingId;
    paidPaymentMethod = paymentMethod;
    _setPaid(bookingId, true);
  }

  @override
  Future<void> markUnpaid({required int bookingId}) async {
    updatedBookingId = bookingId;
    updatedIsPaid = false;
    _setPaid(bookingId, false);
  }

  void _setPaid(int bookingId, bool isPaid) {
    payments = payments
        .map(
          (payment) => payment.bookingId == bookingId
              ? PaymentRecord(
                  bookingId: payment.bookingId,
                  paymentId: payment.paymentId,
                  customerName: payment.customerName,
                  serviceDate: payment.serviceDate,
                  amount: payment.amount,
                  isPaid: isPaid,
                )
              : payment,
        )
        .toList();
  }
}

class _NoopNotificationNotifier extends NotificationNotifier {
  @override
  Future<void> refresh() async {}
}

final _payments = [
  PaymentRecord(
    bookingId: 7,
    paymentId: 9,
    customerName: 'Aina',
    serviceDate: DateTime(2026, 12, 21),
    amount: 80,
    isPaid: false,
  ),
  PaymentRecord(
    bookingId: 8,
    paymentId: 10,
    customerName: 'Bala',
    serviceDate: DateTime(2026, 12, 20),
    amount: 125.5,
    isPaid: true,
  ),
];

Future<void> _pumpPage(
  WidgetTester tester,
  _FakePaymentRepository repository, {
  int? bookingId,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        paymentRepositoryProvider.overrideWithValue(repository),
        notificationProvider.overrideWith(_NoopNotificationNotifier.new),
      ],
      child: MaterialApp(home: PaymentTrackingPage(bookingId: bookingId)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows unpaid and paid payment groups', (tester) async {
    final repository = _FakePaymentRepository(_payments);

    await _pumpPage(tester, repository);

    expect(find.text('Payment Tracking'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Aina'), findsOneWidget);
    expect(find.text('Bala'), findsOneWidget);
    expect(find.textContaining('RM 80.00'), findsOneWidget);
    expect(find.textContaining('RM 125.50'), findsOneWidget);
  });

  testWidgets('searches by trimmed customer name', (tester) async {
    final repository = _FakePaymentRepository(_payments);

    await _pumpPage(tester, repository);
    await tester.enterText(find.byType(TextFormField).at(1), '  Aina  ');
    await tester.tap(find.byTooltip('Search by Customer name'));
    await tester.pumpAndSettle();

    expect(repository.searchedCustomer, 'Aina');
    expect(find.text('Aina'), findsOneWidget);
    expect(find.text('Bala'), findsNothing);
  });

  testWidgets('confirms marking a paid payment as unpaid', (tester) async {
    final repository = _FakePaymentRepository(_payments);

    await _pumpPage(tester, repository);
    await tester.tap(find.text('Mark as UNPAID'));
    await tester.pumpAndSettle();

    expect(find.text('Mark as unpaid?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(repository.updatedBookingId, 8);
    expect(repository.updatedIsPaid, isFalse);
    expect(find.text('Marked as unpaid'), findsOneWidget);
    expect(find.text('Mark as PAID'), findsWidgets);
  });

  testWidgets('records a payment using the selected payment method', (
    tester,
  ) async {
    final repository = _FakePaymentRepository(_payments);

    await _pumpPage(tester, repository);
    await tester.tap(find.text('Mark as PAID'));
    await tester.pumpAndSettle();

    final confirmButton = find.widgetWithText(FilledButton, 'Confirm');
    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNull);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('E-Wallet').last);
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(confirmButton).onPressed, isNotNull);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(repository.paidBookingId, 7);
    expect(repository.paidPaymentMethod, 'E-Wallet');
    expect(find.text('Marked as paid'), findsOneWidget);
    expect(find.text('Mark as UNPAID'), findsWidgets);
  });

  testWidgets('shows an empty state when there are no payments', (
    tester,
  ) async {
    await _pumpPage(tester, _FakePaymentRepository([]));

    expect(find.text('No payments found'), findsOneWidget);
  });
}
