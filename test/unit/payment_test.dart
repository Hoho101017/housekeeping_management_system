import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/payments/data/payment_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

PaymentRepository _repositoryReturning(
  Object? body, {
  int status = 200,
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
        status,
        request: request,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  addTearDown(client.dispose);
  return PaymentRepository(client);
}

Map<String, dynamic> _paymentRow({
  required int bookingId,
  required int paymentId,
  required String customerName,
  required String serviceDate,
  required num amount,
  required String status,
}) => {
  'Booking_ID': bookingId,
  'Payment_ID': paymentId,
  'Service_Date': serviceDate,
  'Service_Price': amount,
  'Customer': {'Customer_Name': customerName},
  'Payment': {'Payment_Status': status},
};

void main() {
  group('PaymentRepository.getPayments', () {
    test('maps joined payment rows and applies search filters', () async {
      late http.Request request;
      final repository = _repositoryReturning([
        _paymentRow(
          bookingId: 7,
          paymentId: 9,
          customerName: 'Aina',
          serviceDate: '2026-12-21',
          amount: 80,
          status: 'Unpaid',
        ),
      ], onRequest: (value) => request = value);

      final payments = await repository.getPayments(
        date: DateTime(2026, 12, 21, 14),
        customerName: 'Aina',
        bookingId: '7',
      );

      expect(payments, hasLength(1));
      expect(payments.single.bookingId, 7);
      expect(payments.single.paymentId, 9);
      expect(payments.single.customerName, 'Aina');
      expect(payments.single.serviceDate, DateTime(2026, 12, 21));
      expect(payments.single.amount, 80.0);
      expect(payments.single.isPaid, isFalse);
      expect(request.url.queryParameters['Service_Date'], 'eq.2026-12-21');
      expect(
        request.url.queryParameters['Customer.Customer_Name'],
        'ilike.%Aina%',
      );
      expect(request.url.queryParameters['Booking_ID'], 'eq.7');
      expect(
        request.url.queryParameters['order'],
        'Service_Date.desc.nullslast',
      );
    });

    test(
      'returns no matches for a non-numeric booking ID without a request',
      () async {
        var requestCount = 0;
        final repository = _repositoryReturning(
          const [],
          onRequest: (_) => requestCount++,
        );

        expect(await repository.getPayments(bookingId: 'not-an-id'), isEmpty);
        expect(requestCount, 0);
      },
    );
  });

  group('PaymentRepository mutations', () {
    test('markPaid calls the booking RPC with the payment method', () async {
      late http.Request request;
      final repository = _repositoryReturning(
        null,
        onRequest: (value) => request = value,
      );

      await repository.markPaid(bookingId: 7, paymentMethod: 'E-Wallet');

      expect(request.method, 'POST');
      expect(request.url.path, endsWith('/rest/v1/rpc/mark_booking_paid'));
      expect(jsonDecode(request.body), {
        'p_booking_id': 7,
        'p_method': 'E-Wallet',
      });
    });

    test('markUnpaid calls the booking RPC', () async {
      late http.Request request;
      final repository = _repositoryReturning(
        null,
        onRequest: (value) => request = value,
      );

      await repository.markUnpaid(bookingId: 7);

      expect(request.method, 'POST');
      expect(request.url.path, endsWith('/rest/v1/rpc/mark_booking_unpaid'));
      expect(jsonDecode(request.body), {'p_booking_id': 7});
    });
  });
}
