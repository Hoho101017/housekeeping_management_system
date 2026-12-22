
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/presentation/screens/add_expense_page.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_repository.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';

// Fake repository prevents the test from accessing the real database.
class FakeExpenseRepository extends ExpenseRepository {
  FakeExpenseRepository()
      : super(
    SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
      ),
    ),
  );

  // Count how many times add() is called.
  int addCallCount = 0;

  @override
  Future<void> add({
    required ExpenseType type,
    required double amount,
    required DateTime date,
    required EntryMethod method,
    String? receiptNumber,
    String? description,
    File? receipt,
  }) async {
    addCallCount++;
  }
}

void main() {
  testWidgets(
    'System rejects expense submission when amount is empty',
        (WidgetTester tester) async {
      // Arrange: Create the fake repository.
      final fakeRepository = FakeExpenseRepository();

      // Arrange: Build the Add Expense page.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseRepositoryProvider.overrideWithValue(fakeRepository),
          ],
          child: const MaterialApp(
            home: AddExpensePage(
              method: EntryMethod.manual,
              embedded: true,
            ),
          ),
        ),
      );

      // Act: Select Petrol as the expense type.
      await tester.tap(find.text('Petrol'));
      await tester.pumpAndSettle();

      // Act: Leave the amount field empty.
      final amountField = find.byType(TextFormField).first;

      await tester.enterText(amountField, '');
      await tester.pump();

      // Act: Scroll to the Save Expense button.
      await tester.scrollUntilVisible(
        find.text('SAVE EXPENSE'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.pumpAndSettle();

      // Act: Tap Save Expense.
      await tester.tap(find.text('SAVE EXPENSE'));
      await tester.pumpAndSettle();

      // Assert: The required amount error should appear.
      expect(
        find.text('Please enter the amount'),
        findsOneWidget,
      );

      // Assert: No expense should be saved.
      expect(fakeRepository.addCallCount, 0);

    },
  );

  testWidgets(
    'System rejects expense amount of zero',
        (WidgetTester tester) async {
      // Arrange: Create the fake repository.
      final fakeRepository = FakeExpenseRepository();

      // Arrange: Build the Add Expense page.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseRepositoryProvider.overrideWithValue(fakeRepository),
          ],
          child: const MaterialApp(
            home: AddExpensePage(
              method: EntryMethod.manual,
              embedded: true,
            ),
          ),
        ),
      );

      // Act: Select Petrol.
      await tester.tap(find.text('Petrol'));
      await tester.pumpAndSettle();

      // Act: Enter zero as the expense amount.
      await tester.enterText(
        find.byType(TextFormField).first,
        '0',
      );

      // Scroll until the Save Expense button is visible.
      await tester.scrollUntilVisible(
        find.text('SAVE EXPENSE'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Act: Attempt to save the expense.
      await tester.tap(find.text('SAVE EXPENSE'));
      await tester.pumpAndSettle();

      // Assert: The validation error should appear.
      expect(
        find.text('Amount must be more than 0'),
        findsOneWidget,
      );

      // Assert: The repository must not save the expense.
      expect(fakeRepository.addCallCount, 0);

      // Print the actual test result.
      debugPrint('Actual Result: Amount must be more than 0');
      debugPrint('Repository add calls: ${fakeRepository.addCallCount}');
      debugPrint('TC-03: PASSED');
    },
  );

}
