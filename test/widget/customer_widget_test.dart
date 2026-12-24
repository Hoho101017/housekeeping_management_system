// Covers: customer_profile.dart, customer_add.dart, customer_detail.dart
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/data/customer_repository.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_add.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_detail.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_profile.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';

class FakeRepository implements CustomerRepository {
  List<CustomerSummary> customers = [];
  CustomerDetail detail = normal;
  Object? loadError;
  Object? writeError;
  Completer<void>? gate;
  CustomerDetail? added;
  CustomerDetail? saved;

  @override
  Future<List<CustomerSummary>> list() async {
    if (loadError != null) throw loadError!;
    return customers;
  }

  @override
  Future<CustomerDetail> get(int id) async {
    if (loadError != null) throw loadError!;
    return detail;
  }

  @override
  Future<int> add(CustomerDetail customer) async {
    await gate?.future;
    if (writeError != null) throw writeError!;
    added = customer;
    return 1;
  }

  @override
  Future<void> save(CustomerDetail customer) async {
    if (writeError != null) throw writeError!;
    saved = customer;
    detail = customer;
  }
}

const normal = CustomerDetail(
  id: 1,
  name: 'Bala',
  phone: '0123456789',
  address: 'Kuching',
  type: CustomerType.normal,
  referralSource: 'Friend',
);

const regular = CustomerDetail(
  id: 2,
  name: 'Aminah',
  phone: '0198765432',
  address: 'Samarahan',
  type: CustomerType.regular,
  serviceFrequency: 'Weekly',
  preferredDay: 'Monday',
  preferredTime: '09:00-12:00',
  specialRequest: 'No bleach',
  defaultPrice: 80,
);

Future<void> pumpPage(
  WidgetTester tester,
  FakeRepository repo,
  Widget page,
) async {
  // Tall screen so that long forms are fully built and tappable.
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null, // show errors at once, no automatic retry
      overrides: [customerRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(home: page),
    ),
  );
  await tester.pumpAndSettle();
  await clearMessages(tester);
}

Future<void> clearMessages(WidgetTester tester) async {
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
      .clearSnackBars();
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextFormField, label), text);
  await tester.pump();
}

Future<void> pickBothTimes(WidgetTester tester) async {
  await tap(tester, find.text('Select start time'));
  await tap(tester, find.text('OK')); // default 09:00
  await tap(tester, find.text('Select end time'));
  await tap(tester, find.text('OK')); // default 12:00
}

final addButton = find.widgetWithText(ElevatedButton, 'Add Customer');
final saveButton = find.widgetWithText(FilledButton, 'Save');

Future<void> fillBasicDetails(WidgetTester tester) async {
  await enter(tester, 'Customer Name', ' Chong ');
  await enter(tester, 'Phone Number', '012-3456789');
  await enter(tester, 'Address', 'Kuching');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The detail page creates AutoSchedulingService itself, so Supabase
  // must be initialised. Every request gets an empty result.
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
      httpClient: MockClient(
        (request) async => http.Response(
          '[]',
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
  });

  group('Customer list page', () {
    testWidgets('shows cards, searches and clears', (tester) async {
      final repo = FakeRepository()
        ..customers = const [
          CustomerSummary(
            id: 2,
            name: 'Aminah',
            phone: '0198765432',
            type: CustomerType.regular,
          ),
          CustomerSummary(
            id: 1,
            name: 'Bala',
            phone: '0123456789',
            type: CustomerType.normal,
          ),
        ];
      await pumpPage(tester, repo, const CustomerProfilePage());

      expect(find.byType(CustomerCard), findsNWidgets(2));
      expect(find.byType(RegularBadge), findsOneWidget);
      expect(find.text('012-3456789'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No customers match your search.'), findsOneWidget);

      await tap(tester, find.byTooltip('Clear search'));
      expect(find.byType(CustomerCard), findsNWidgets(2));

      await tap(tester, find.text('Bala'));
      expect(find.text('Customer Details'), findsOneWidget);
    });

    testWidgets('shows the empty message', (tester) async {
      await pumpPage(tester, FakeRepository(), const CustomerProfilePage());
      expect(find.text('No customers yet.'), findsOneWidget);
    });

    testWidgets('shows an error and reloads on Retry', (tester) async {
      final repo = FakeRepository()..loadError = Exception('offline');
      await pumpPage(tester, repo, const CustomerProfilePage());
      expect(find.text('Could not load customers.'), findsOneWidget);

      repo.loadError = null;
      await tap(tester, find.text('Retry'));
      expect(find.text('No customers yet.'), findsOneWidget);
    });
  });

  group('Add customer page', () {
    testWidgets('requires name, phone and address', (tester) async {
      await pumpPage(tester, FakeRepository(), const AddCustomerPage());
      await tap(tester, addButton);
      expect(find.text('Please enter customer name'), findsOneWidget);
      expect(find.text('Please enter phone number'), findsOneWidget);
      expect(find.text('Please enter customer address'), findsOneWidget);

      await enter(tester, 'Phone Number', '123');
      await tap(tester, addButton);
      expect(find.text('Please enter a valid phone number'), findsOneWidget);
    });

    testWidgets('adds a normal customer and returns to list', (tester) async {
      final repo = FakeRepository();
      await pumpPage(tester, repo, const CustomerProfilePage());
      await tap(tester, find.byTooltip('Add Customer'));

      await fillBasicDetails(tester);
      await enter(tester, 'Referral Source', 'Facebook');
      await tap(tester, addButton);

      expect(repo.added!.name, 'Chong');
      expect(repo.added!.phone, '0123456789');
      expect(repo.added!.referralSource, 'Facebook');
      expect(find.text('Customer added successfully!'), findsOneWidget);
      expect(find.text('Customer Profile'), findsOneWidget);
    });

    testWidgets('adds a regular customer with a service plan', (tester) async {
      final repo = FakeRepository();
      await pumpPage(tester, repo, const CustomerProfilePage());
      await tap(tester, find.byTooltip('Add Customer'));
      await fillBasicDetails(tester);
      await tap(tester, find.text('Normal Customer'));
      await tap(tester, find.text('Regular Customer').last);

      await tap(tester, addButton);
      expect(
        find.text('Please select both start and end times.'),
        findsOneWidget,
      );
      await clearMessages(tester);

      final frequencyDropdown = find.ancestor(
        of: find.text('Select service frequency'),
        matching: find.byType(DropdownButtonFormField<String>),
      );
      expect(frequencyDropdown, findsWidgets);
      await tester.ensureVisible(frequencyDropdown);
      await tester.pumpAndSettle();
      await tester.tap(frequencyDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weekly').last);
      await tester.pumpAndSettle();
      final preferredDropdown = find.ancestor(
        of: find.text('Select preferred day'),
        matching: find.byType(DropdownButtonFormField<String>),
      );
      expect(preferredDropdown, findsWidgets);
      await tester.ensureVisible(preferredDropdown);
      await tester.pumpAndSettle();
      await tester.tap(preferredDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monday').last);
      await tester.pumpAndSettle();
      await pickBothTimes(tester);
      await enter(tester, 'Special Request', 'No bleach');

      await enter(tester, 'Default Price (RM)', 'abc');
      await tap(tester, addButton);
      expect(find.text('Please enter a valid price'), findsOneWidget);

      await enter(tester, 'Default Price (RM)', '80');
      await tap(tester, addButton);

      expect(repo.added!.serviceFrequency, 'Weekly');
      expect(repo.added!.preferredDay, 'Monday');
      expect(repo.added!.preferredTime, '09:00-12:00');
      expect(repo.added!.specialRequest, 'No bleach');
      expect(repo.added!.defaultPrice, 80);
    });

    testWidgets('shows loading, then the duplicate phone error', (
      tester,
    ) async {
      final repo = FakeRepository()
        ..gate = Completer<void>()
        ..writeError = const DuplicatePhoneException();
      await pumpPage(tester, repo, const AddCustomerPage());
      await fillBasicDetails(tester);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(
        find.text('This phone number is already registered.'),
        findsOneWidget,
      );
    });

    testWidgets('shows a general error', (tester) async {
      final repo = FakeRepository()..writeError = Exception('offline');
      await pumpPage(tester, repo, const AddCustomerPage());
      await fillBasicDetails(tester);
      await tap(tester, addButton);
      expect(find.textContaining('Failed to add customer'), findsOneWidget);
    });
  });

  group('Customer details page', () {
    const page = CustomerProfileDetailsPage(customerId: 1);

    testWidgets('views a normal customer', (tester) async {
      await pumpPage(tester, FakeRepository(), page);
      expect(find.text('Normal customer'), findsOneWidget);
      expect(find.text('Friend'), findsOneWidget);
      expect(find.text('Activate'), findsNothing);
    });

    testWidgets('views a regular customer', (tester) async {
      await pumpPage(tester, FakeRepository()..detail = regular, page);
      expect(find.text('09:00-12:00'), findsOneWidget);
      expect(find.text('RM 80.00'), findsOneWidget);

      // Open the auto scheduling date picker, then cancel it
      await tap(tester, find.text('Activate'));
      await tap(tester, find.text('Cancel'));
      expect(find.text('Activate'), findsOneWidget);
    });

    testWidgets('shows an error and reloads on Retry', (tester) async {
      final repo = FakeRepository()..loadError = Exception('offline');
      await pumpPage(tester, repo, page);
      expect(find.text('Could not load this customer.'), findsOneWidget);

      repo.loadError = null;
      await tap(tester, find.text('Retry'));
      expect(find.text('Bala'), findsOneWidget);
    });

    testWidgets('edits and saves, and Cancel leaves edit mode', (tester) async {
      final repo = FakeRepository();
      await pumpPage(tester, repo, page);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.widgetWithText(OutlinedButton, 'Cancel'));
      expect(find.text('Customer Details'), findsOneWidget);

      await tap(tester, find.byTooltip('Edit'));
      await enter(tester, 'Name', 'Bala Kumar');
      await enter(tester, 'Referral source', '  ');
      await tap(tester, saveButton);

      expect(repo.saved!.name, 'Bala Kumar');
      expect(repo.saved!.referralSource, isNull);
      expect(find.text('Customer saved'), findsOneWidget);
    });

    testWidgets('keeps the special request when saving', (tester) async {
      final repo = FakeRepository()..detail = regular;
      await pumpPage(tester, repo, page);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, saveButton);

      expect(repo.saved!.preferredTime, '09:00-12:00');
      expect(repo.saved!.specialRequest, 'No bleach');
    });

    testWidgets('changes normal to regular', (tester) async {
      final repo = FakeRepository();
      await pumpPage(tester, repo, page);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.text('Regular'));

      await tap(tester, saveButton);
      expect(
        find.text('Please select both start and end times.'),
        findsOneWidget,
      );
      await clearMessages(tester);

      await tap(tester, find.text('Not set').first);
      await tap(tester, find.text('Monthly').last);
      await tap(tester, find.text('Not set').first);
      await tap(tester, find.text('Friday').last);
      await pickBothTimes(tester);
      await tap(tester, saveButton);

      expect(repo.saved!.type, CustomerType.regular);
      expect(repo.saved!.serviceFrequency, 'Monthly');
      expect(repo.saved!.preferredDay, 'Friday');
    });

    testWidgets('rejects an end time before the start time', (tester) async {
      final repo = FakeRepository()
        ..detail = const CustomerDetail(
          id: 2,
          name: 'Aminah',
          phone: '0198765432',
          address: 'Samarahan',
          type: CustomerType.regular,
          preferredTime: '12:00-09:00',
        );
      await pumpPage(tester, repo, page);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, saveButton);
      expect(
        find.text('End time must be later than start time.'),
        findsOneWidget,
      );
      expect(repo.saved, isNull);
    });

    testWidgets('confirms before removing a service plan', (tester) async {
      final repo = FakeRepository()..detail = regular;
      await pumpPage(tester, repo, page);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.text('Normal'));

      await tap(tester, saveButton);
      await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(repo.saved, isNull);

      await tap(tester, saveButton);
      await tap(tester, find.widgetWithText(FilledButton, 'Change'));
      expect(repo.saved!.type, CustomerType.normal);
      expect(repo.saved!.serviceFrequency, isNull);
    });

    testWidgets('shows save errors', (tester) async {
      final repo = FakeRepository()
        ..writeError = const DuplicatePhoneException();
      await pumpPage(tester, repo, page);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, saveButton);
      expect(
        find.text('That phone number already belongs to another customer.'),
        findsOneWidget,
      );
      await clearMessages(tester);

      repo.writeError = Exception('offline');
      await tap(tester, saveButton);
      expect(find.text('Could not save. Please try again.'), findsOneWidget);
    });
  });
}
