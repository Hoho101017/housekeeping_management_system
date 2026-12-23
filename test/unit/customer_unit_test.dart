// CATEGORY: UNIT TEST
// Covers: customer.dart, customer_repository.dart, customer_provider.dart,
// and the validators in customer_detail.dart
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/data/customer_repository.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_detail.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';

/// Real repository on top of a fake HTTP layer (no real database).
CustomerRepository repoReturning(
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
  return CustomerRepository(client);
}

Map<String, dynamic> summaryRow(int id, String name, String type) => {
  'Customer_ID': id,
  'Customer_Name': name,
  'Customer_Phone': '012345678$id',
  'Customer_Type': type,
};

const customer = CustomerDetail(
  id: 7,
  name: 'Aminah',
  phone: '0123456789',
  address: 'Kuching',
  type: CustomerType.normal,
  referralSource: 'Friend',
);

void main() {
  group('Customer model', () {
    test('CustomerType.fromCode maps codes and rejects unknown ones', () {
      expect(CustomerType.fromCode('N'), CustomerType.normal);
      expect(CustomerType.fromCode('R'), CustomerType.regular);
      expect(() => CustomerType.fromCode('X'), throwsStateError);
    });

    test('formatPhone adds a dash to Malaysian mobile numbers only', () {
      expect(formatPhone('0123456789'), '012-3456789');
      expect(formatPhone('012-3456789'), '012-3456789');
      expect(formatPhone('082123456'), '082123456');
    });

    test('matches searches by name or phone digits', () {
      const c = CustomerSummary(
        id: 1,
        name: 'Aminah Ali',
        phone: '012-3456789',
        type: CustomerType.normal,
      );
      expect(c.matches('  '), isTrue);
      expect(c.matches('amin'), isTrue);
      expect(c.matches('123456'), isTrue);
      expect(c.matches('12-345'), isTrue);
      expect(c.matches('zzz'), isFalse);
      expect(c.matches('999'), isFalse);
    });

    test('isRegular depends on the type', () {
      expect(customer.isRegular, isFalse);
    });
  });

  group('Validators', () {
    test('name and address are required', () {
      expect(validateCustomerName(null), 'Name is required');
      expect(validateCustomerName('Ali'), isNull);
      expect(validateCustomerAddress(' '), 'Address is required');
      expect(validateCustomerAddress('Kuching'), isNull);
    });

    test('phone must have 9 to 11 digits', () {
      expect(validateCustomerPhone(''), 'Phone is required');
      expect(validateCustomerPhone('12345678'), isNotNull);
      expect(validateCustomerPhone('123456789012'), isNotNull);
      expect(validateCustomerPhone('012-3456789'), isNull);
    });

    test('default price is optional but cannot be negative or text', () {
      expect(validateDefaultPrice(''), isNull);
      expect(validateDefaultPrice('80.50'), isNull);
      expect(validateDefaultPrice('-1'), isNotNull);
      expect(validateDefaultPrice('abc'), isNotNull);
    });
  });

  group('CustomerRepository', () {
    test('list sorts customers A-Z ignoring case', () async {
      final repo = repoReturning([
        summaryRow(1, 'chong', 'N'),
        summaryRow(2, 'Aminah', 'R'),
        summaryRow(3, 'bala', 'N'),
      ]);
      final result = await repo.list();
      expect(result.map((c) => c.name), ['Aminah', 'bala', 'chong']);
      expect(result.first.type, CustomerType.regular);
    });

    test('get reads a regular plan returned as a list', () async {
      final repo = repoReturning({
        ...summaryRow(2, 'Aminah', 'R'),
        'Customer_Address': 'Kuching',
        'Normal_Customer': null,
        'Regular_Customer': [
          {
            'Service_Frequency': 'Weekly',
            'Preferred_Day': 'Monday',
            'Preferred_Time': '09:00-12:00',
            'Special_Request': 'No bleach',
            'Default_Price': 80,
          },
        ],
      });
      final result = await repo.get(2);
      expect(result.serviceFrequency, 'Weekly');
      expect(result.specialRequest, 'No bleach');
      expect(result.defaultPrice, 80.0);
    });

    test('get reads a normal record returned as a map', () async {
      final repo = repoReturning({
        ...summaryRow(3, 'Bala', 'N'),
        'Customer_Address': null,
        'Normal_Customer': {'Referral_Source': 'Friend'},
        'Regular_Customer': <Object>[],
      });
      final result = await repo.get(3);
      expect(result.address, '');
      expect(result.referralSource, 'Friend');
      expect(result.defaultPrice, isNull);
    });

    test('add sends the fields and returns the new ID', () async {
      late Map<String, dynamic> sent;
      final repo = repoReturning(
        42,
        onRequest: (r) => sent = jsonDecode(r.body) as Map<String, dynamic>,
      );
      expect(await repo.add(customer), 42);
      expect(sent['p_name'], 'Aminah');
      expect(sent['p_type'], 'N');
    });

    test('save sends the customer ID', () async {
      late Map<String, dynamic> sent;
      final repo = repoReturning(
        null,
        onRequest: (r) => sent = jsonDecode(r.body) as Map<String, dynamic>,
      );
      await repo.save(customer);
      expect(sent['p_customer_id'], 7);
    });

    test('a duplicate phone becomes DuplicatePhoneException', () async {
      final repo = repoReturning({
        'code': '23505',
        'message': 'duplicate',
      }, status: 409);
      await expectLater(
        repo.add(customer),
        throwsA(isA<DuplicatePhoneException>()),
      );
      await expectLater(
        repo.save(customer),
        throwsA(isA<DuplicatePhoneException>()),
      );
    });

    test('other database errors are passed on', () async {
      final repo = repoReturning({
        'code': '23514',
        'message': 'check failed',
      }, status: 400);
      await expectLater(repo.add(customer), throwsA(isA<PostgrestException>()));
      await expectLater(
        repo.save(customer),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('Providers', () {
    test('list, detail and search filter work together', () async {
      // One mock answers the list first, then the detail request.
      final listRepo = repoReturning([
        summaryRow(1, 'Aminah', 'N'),
        summaryRow(2, 'Bala', 'R'),
      ]);
      final container = ProviderContainer(
        overrides: [customerRepositoryProvider.overrideWithValue(listRepo)],
      );
      addTearDown(container.dispose);
      container.listen(visibleCustomersProvider, (_, _) {});
      await container.read(customerListProvider.future);

      expect(container.read(visibleCustomersProvider).value, hasLength(2));
      container.read(customerSearchQueryProvider.notifier).set('bal');
      expect(
        container.read(visibleCustomersProvider).value!.single.name,
        'Bala',
      );
    });

    test('customerDetailProvider loads by ID', () async {
      final container = ProviderContainer(
        overrides: [
          customerRepositoryProvider.overrideWithValue(
            repoReturning(summaryRow(5, 'Chong', 'N')),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(customerDetailProvider(5), (_, _) {});
      final result = await container.read(customerDetailProvider(5).future);
      expect(result.name, 'Chong');
    });
  });
}
