import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/data/customer_repository.dart';

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => CustomerRepository(Supabase.instance.client),
);

// All customers are sorted in A-Z order.
final customerListProvider = FutureProvider<List<CustomerSummary>>(
  (ref) => ref.watch(customerRepositoryProvider).list(),
);

// Customer with type-specific fields ('N','R')
final customerDetailProvider = FutureProvider.family<CustomerDetail, int>((
  ref,
  id,
) {
  return ref.watch(customerRepositoryProvider).get(id);
});

// Search text
class CustomerSearchQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final customerSearchQueryProvider =
    NotifierProvider<CustomerSearchQuery, String>(CustomerSearchQuery.new);

// Display the customer list after the search filter is applied
final visibleCustomersProvider = Provider<AsyncValue<List<CustomerSummary>>>((
  ref,
) {
  final query = ref.watch(customerSearchQueryProvider);
  return ref
      .watch(customerListProvider)
      .whenData((all) => all.where((c) => c.matches(query)).toList());
});
