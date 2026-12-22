import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/presentation/screens/add_expense_page.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_repository.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';

// STEP 1: Create a Fake Repository.
// It records the submitted expense without writing to Supabase.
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

  // Store the values received from AddExpensePage.
  int addCallCount = 0;
  ExpenseType? savedType;
  double? savedAmount;
  DateTime? savedDate;
  EntryMethod? savedMethod;

  // Override add() so the test does not access the real database.
  @override
  Future<void> add({
    required ExpenseType type,
    required double amount,
    required DateTime date,
    required EntryMethod method,
    String? receiptNumber,
    String? description,
    dynamic receipt,
  }) async {
    addCallCount++;

    savedType = type;
    savedAmount = amount;
    savedDate = date;
    savedMethod = method;
  }
}

void main() {
  // TEST 1: Admin successfully adds a business expense.
  testWidgets(
    'Admin can add a business expense successfully',
        (WidgetTester tester) async {

      // STEP 2: Prepare the Fake Repository.
      final fakeRepository = FakeExpenseRepository();

      // Track whether the page reports a successful save.
      bool savedCallbackCalled = false;

      // STEP 3: Build the Add Expense page.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseRepositoryProvider.overrideWithValue(
              fakeRepository,
            ),
          ],
          child: MaterialApp(
            home: AddExpensePage(
              method: EntryMethod.manual,
              embedded: true,
              onSaved: () {
                savedCallbackCalled = true;
              },
            ),
          ),
        ),
      );
      // DEBUG STEP 1: Check whether AddExpensePage is mounted.
      expect(find.byType(AddExpensePage), findsOneWidget);

      // DEBUG STEP 2: Check whether the expense form is displayed.
          expect(find.text('Expense type *'), findsOneWidget);
          expect(find.text('Amount (RM) *'), findsOneWidget);

      // DEBUG STEP 3: Check whether the Save button exists.
          debugDumpApp();

      // DEBUG STEP 4: Print the number of FilledButton widgets.
          debugPrint(
            'FilledButton count: ${find.byType(FilledButton).evaluate().length}',
          );

      // DEBUG STEP 5: Check whether the button text exists.
          debugPrint(
            'SAVE EXPENSE count: ${find.text('SAVE EXPENSE').evaluate().length}',
          );
      // STEP 4: Select Petrol.
      await tester.tap(find.text('Petrol'));
      await tester.pumpAndSettle();

      // STEP 5: Enter the expense amount.
      await tester.enterText(
        find.byType(TextFormField).first,
        '500.00',
      );


      // STEP 6: Scroll until the Save Expense button becomes visible.

// ListView lazily builds its children.
// Scroll down so Flutter builds the button.
          await tester.scrollUntilVisible(
            find.text('SAVE EXPENSE'),
            300,
            scrollable: find.byType(Scrollable).first,
          );

          await tester.pumpAndSettle();

// Find the FilledButton containing SAVE EXPENSE.
          final saveExpenseButton = find.ancestor(
            of: find.text('SAVE EXPENSE'),
            matching: find.byType(FilledButton),
          );

// Verify that the button exists.
          expect(saveExpenseButton, findsOneWidget);

// Tap the Save Expense button.
          await tester.tap(saveExpenseButton);
          await tester.pumpAndSettle();

      // STEP 7: Verify the confirmation dialog.
      expect(
        find.text('Confirm expense'),
        findsOneWidget,
      );

      // Verify the selected expense information.
      expect(find.text('Type: Petrol'), findsOneWidget);
      expect(find.text('Amount: RM 500.00'), findsOneWidget);

      // STEP 8: Confirm the expense.
      await tester.tap(
        find.widgetWithText(FilledButton, 'Save'),
      );
      await tester.pumpAndSettle();

      // STEP 9: Verify the repository received the correct data.
      expect(fakeRepository.addCallCount, 1);
      expect(fakeRepository.savedType, ExpenseType.petrol);
      expect(fakeRepository.savedAmount, 500.00);
      expect(fakeRepository.savedMethod, EntryMethod.manual);

      // Verify the selected date is today.
      final today = DateUtils.dateOnly(DateTime.now());
      expect(fakeRepository.savedDate, today);

      // STEP 10: Verify the page reports successful saving.
      expect(savedCallbackCalled, isTrue);
    },
  );
}
