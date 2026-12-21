import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/payments/data/payment_repository.dart';
import 'package:housekeeping_management_system/features/notifications/providers/notifications_provider.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => PaymentRepository(Supabase.instance.client),
);

class PaymentState {
  final List<PaymentRecord> results;
  final bool loading;
  final String? error;
  const PaymentState({
    this.results = const [],
    this.loading = false,
    this.error,
  });
}

class PaymentNotifier extends Notifier<PaymentState> {
  DateTime? _date;
  String? _customer;
  String? _bookingId;

  @override
  PaymentState build() => const PaymentState();

  PaymentRepository get _repo => ref.read(paymentRepositoryProvider);

  Future<void> search({
    DateTime? date,
    String? customerName,
    String? bookingId,
  }) async {
    _date = date;
    _customer = customerName;
    _bookingId = bookingId;
    await _load();
  }

  Future<void> _load() async {
    state = const PaymentState(loading: true);
    try {
      final data = await _repo.getPayments(
        date: _date,
        customerName: _customer,
        bookingId: _bookingId,
      );
      state = PaymentState(results: data);
    } catch (e) {
      state = const PaymentState(
        error: 'Could not load payments. Please try again.',
      );
    }
  }

  Future<void> markPaid(
    PaymentRecord record, {
    required String paymentMethod,
  }) async {
    await _repo.markPaid(
      paymentId: record.paymentId,
      paymentMethod: paymentMethod,
    );
    ref.read(notificationProvider.notifier).refresh();
    await _load();
  }

  Future<void> markUnpaid(PaymentRecord record) async {
    await _repo.updatePayment(record.bookingId, isPaid: false);
    await _load();
  }
}

final paymentProvider = NotifierProvider<PaymentNotifier, PaymentState>(
  PaymentNotifier.new,
);
