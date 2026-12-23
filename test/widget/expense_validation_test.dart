import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/data/expense.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_repository.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/add_expense_page.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/expense_records_page.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';

// Fake repository prevents the test from accessing the real database.
class FakeExpenseRepository extends ExpenseRepository {
  FakeExpenseRepository([List<Expense> initialExpenses = const []])
    : _expenses = List<Expense>.from(initialExpenses),
      super(
        SupabaseClient(
          'https://example.supabase.co',
          'test-anon-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final List<Expense> _expenses;

  // Count how many times add() and delete() are called.
  int addCallCount = 0;
  int deleteCallCount = 0;
  int? deletedId;

  @override
  Future<List<Expense>> fetchByMonth(int year, int month) async {
    return List<Expense>.from(_expenses);
  }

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

  @override
  Future<void> delete(int id) async {
    deleteCallCount++;
    deletedId = id;
    _expenses.removeWhere((e) => e.id == id);
  }
}

void main() {
  testWidgets(
    'Task 3: System rejects expense submission when amount is empty',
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
            home: AddExpensePage(method: EntryMethod.manual, embedded: true),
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
      expect(find.text('Please enter the amount'), findsOneWidget);

      // Assert: No expense should be saved.
      expect(fakeRepository.addCallCount, 0);
    },
  );

  testWidgets('System rejects expense amount of zero', (
    WidgetTester tester,
  ) async {
    // Arrange: Create the fake repository.
    final fakeRepository = FakeExpenseRepository();

    // Arrange: Build the Add Expense page.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseRepositoryProvider.overrideWithValue(fakeRepository),
        ],
        child: const MaterialApp(
          home: AddExpensePage(method: EntryMethod.manual, embedded: true),
        ),
      ),
    );

    // Act: Select Petrol.
    await tester.tap(find.text('Petrol'));
    await tester.pumpAndSettle();

    // Act: Enter zero as the expense amount.
    await tester.enterText(find.byType(TextFormField).first, '0');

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
    expect(find.text('Amount must be more than 0'), findsOneWidget);

    // Assert: The repository must not save the expense.
    expect(fakeRepository.addCallCount, 0);

    // Print the actual test result.
    debugPrint('Actual Result: Amount must be more than 0');
    debugPrint('Repository add calls: ${fakeRepository.addCallCount}');
    debugPrint('TC-03: PASSED');
  });

  testWidgets(
    'Task 4: Delete confirmation dialog responds properly to Cancel and Confirm',
    (WidgetTester tester) async {
      // Arrange: Prepare one expense record (no receipt image).
      final sampleExpense = Expense(
        id: 123,
        type: ExpenseType.petrol,
        amount: 500.00,
        date: DateTime.now(),
        entryMethod: EntryMethod.manual,
      );

      final fakeRepository = FakeExpenseRepository([sampleExpense]);

      // Arrange: Open ExpenseRecordsPage with the fake repository.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseRepositoryProvider.overrideWithValue(fakeRepository),
          ],
          child: const MaterialApp(home: ExpenseRecordsPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Act: Tap the expense record to open the details bottom sheet.
      expect(find.text('Petrol'), findsOneWidget);
      await tester.tap(find.text('Petrol'));
      await tester.pumpAndSettle();
      expect(find.text('Manual entry'), findsOneWidget);

      // Act: Tap the Delete icon button.
      final deleteButton = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Delete expense',
      );
      expect(deleteButton, findsOneWidget);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      // Assert: Confirmation dialog appears.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Delete Expense?'), findsOneWidget);
      expect(
        find.text(
          'Are you sure you want to delete this expense? '
          'This action cannot be undone.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Delete'), findsOneWidget);

      // Act: Tap Cancel.
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      // Assert: Dialog closes, details sheet stays open, nothing deleted.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Manual entry'), findsOneWidget);
      expect(fakeRepository.deleteCallCount, 0);
      expect(fakeRepository.deletedId, isNull);

      // Act: Tap Delete again and confirm deletion.
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();
      expect(find.text('Delete Expense?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      // Assert: Dialog and sheet close, SnackBar shows, list refreshes to empty.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Manual entry'), findsNothing);
      expect(find.text('Petrol'), findsNothing);
      expect(find.text('Expense deleted successfully.'), findsOneWidget);
      expect(find.text('No expenses recorded for this month'), findsOneWidget);
      expect(fakeRepository.deleteCallCount, 1);
      expect(fakeRepository.deletedId, 123);

      // Let SnackBar dismiss cleanly.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      // Print the actual test result.
      debugPrint('Actual Result: Dialog handled Cancel and Confirm');
      debugPrint('Repository delete calls: ${fakeRepository.deleteCallCount}');
      debugPrint('Deleted expense ID: ${fakeRepository.deletedId}');
      debugPrint('Task 4 (TC-04): PASSED');
    },
  );
}
