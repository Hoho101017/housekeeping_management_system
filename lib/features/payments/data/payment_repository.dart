import 'package:supabase_flutter/supabase_flutter.dart';

/// One payment row shown on the Payment Tracking screen.
class PaymentRecord {
  final int bookingId;
  final int paymentId;
  final String customerName;
  final DateTime serviceDate;
  final double amount;
  final bool isPaid;

  const PaymentRecord({
    required this.bookingId,
    required this.paymentId,
    required this.customerName,
    required this.serviceDate,
    required this.amount,
    required this.isPaid,
  });
}

class PaymentRepository {
  PaymentRepository(this._client);
  final SupabaseClient _client;

  Future<List<PaymentRecord>> getPayments({
    DateTime? date,
    String? customerName,
    String? bookingId,
  }) async {
    var query = _client
        .from('Booking')
        .select(
          'Booking_ID, Payment_ID, Service_Date, Service_Price, '
          'Customer!inner(Customer_Name), Payment!inner(Payment_Status)',
        );

    if (date != null) {
      query = query.eq('Service_Date', date.toIso8601String().substring(0, 10));
    }
    if (customerName != null) {
      query = query.ilike('Customer.Customer_Name', '%$customerName%');
    }
    if (bookingId != null) {
      final id = int.tryParse(bookingId);
      if (id == null) return []; // not a number, so nothing can match
      query = query.eq('Booking_ID', id);
    }

    final rows = await query.order('Service_Date', ascending: false);

    return rows.map((r) {
      return PaymentRecord(
        bookingId: r['Booking_ID'] as int,
        paymentId: (r['Payment_ID'] as num).toInt(),
        customerName: (r['Customer'] as Map)['Customer_Name'] as String,
        serviceDate: DateTime.parse(r['Service_Date'] as String),
        amount: (r['Service_Price'] as num).toDouble(),
        isPaid: (r['Payment'] as Map)['Payment_Status'] == 'Paid',
      );
    }).toList();
  }

  Future<void> markPaid({
    required int bookingId,
    required String paymentMethod,
  }) async {
    await _client.rpc(
      'mark_booking_paid',
      params: {'p_booking_id': bookingId, 'p_method': paymentMethod},
    );
  }

  Future<void> markUnpaid({required int bookingId}) async {
    await _client.rpc(
      'mark_booking_unpaid',
      params: {'p_booking_id': bookingId},
    );
  }
}
