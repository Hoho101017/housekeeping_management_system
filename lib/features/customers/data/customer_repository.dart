import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';

class CustomerRepository {
  CustomerRepository(this._client);

  final SupabaseClient _client;

  // All customers are sorted in A-Z order.
  Future<List<CustomerSummary>> list() async {
    final rows = await _client
        .from('Customer')
        .select('Customer_ID, Customer_Name, Customer_Phone, Customer_Type');
    final customers = rows.map(_summaryFromRow).toList();
    customers.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return customers;
  }

  Future<CustomerDetail> get(int id) async {
    final row = await _client
        .from('Customer')
        .select('*, Normal_Customer(*), Regular_Customer(*)')
        .eq('Customer_ID', id)
        .single();
    return _detailFromRow(row);
  }

  // Add function in customer profile
  Future<int> add(CustomerDetail customer) async {
    try {
      final result = await _client.rpc(
        'add_customer',
        params: {
          'p_name': customer.name,
          'p_phone': customer.phone,
          'p_address': customer.address,
          'p_type': customer.type.code,
          'p_referral_source': customer.referralSource,
          'p_service_frequency': customer.serviceFrequency,
          'p_preferred_day': customer.preferredDay,
          'p_preferred_time': customer.preferredTime,
          'p_special_request': customer.specialRequest,
          'p_default_price': customer.defaultPrice,
        },
      );

      return (result as num).toInt();
    } on PostgrestException catch (e) {
      // 23505 = unique_violation (duplicate phone number)
      if (e.code == '23505') {
        throw const DuplicatePhoneException();
      }
      rethrow;
    }
  }

  /*Save both base fields and type-specific fields, including customer type
    switch between normal and regular. So when database call, the function either 
    execute successfully or rolls back.*/

  Future<void> save(CustomerDetail customer) async {
    try {
      await _client.rpc(
        'save_customer',
        params: {
          'p_customer_id': customer.id,
          'p_name': customer.name,
          'p_phone': customer.phone,
          'p_address': customer.address,
          'p_type': customer.type.code,
          'p_referral_source': customer.referralSource,
          'p_service_frequency': customer.serviceFrequency,
          'p_preferred_day': customer.preferredDay,
          'p_preferred_time': customer.preferredTime,
          'p_special_request': customer.specialRequest,
          'p_default_price': customer.defaultPrice,
        },
      );
    } on PostgrestException catch (e) {
      // 23505 = unique_violation (unique phone number).
      if (e.code == '23505') throw const DuplicatePhoneException();
      rethrow;
    }
  }
}

//Content in customer card

CustomerSummary _summaryFromRow(Map<String, dynamic> row) {
  return CustomerSummary(
    id: (row['Customer_ID'] as num).toInt(),
    name: row['Customer_Name'] as String,
    phone: row['Customer_Phone'] as String,
    type: CustomerType.fromCode(row['Customer_Type'] as String),
  );
}

CustomerDetail _detailFromRow(Map<String, dynamic> row) {
  final normal = _embedded(row['Normal_Customer']);
  final regular = _embedded(row['Regular_Customer']);
  return CustomerDetail(
    id: (row['Customer_ID'] as num).toInt(),
    name: row['Customer_Name'] as String,
    phone: row['Customer_Phone'] as String,
    address: (row['Customer_Address'] as String?) ?? '',
    type: CustomerType.fromCode(row['Customer_Type'] as String),
    referralSource: normal?['Referral_Source'] as String?,
    serviceFrequency: regular?['Service_Frequency'] as String?,
    preferredDay: regular?['Preferred_Day'] as String?,
    preferredTime: regular?['Preferred_Time'] as String?,
    specialRequest: regular?['Special_Request'] as String?,
    defaultPrice: (regular?['Default_Price'] as num?)?.toDouble(),
  );
}

/* Accept both Map data formats and List containing a Map data formats
   that returned by Supabase (PostgREST)*/
Map<String, dynamic>? _embedded(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is List && value.isNotEmpty) {
    return value.first as Map<String, dynamic>;
  }
  return null;
}
