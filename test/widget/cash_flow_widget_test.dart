import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/finance/data/cash_flow.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/monthly_cash_flow_page.dart';
import 'package:housekeeping_management_system/features/finance/providers/cash_flow_providers.dart';

YearData _buildSampleYearData() {
  final months = List.generate(12, (_) => MonthTotals());
  months[11] // December 2026 (profit)
    ..income = 1200.50
    ..businessExpenses = 250.25
    ..salary = 400.00
    ..byType[ExpenseType.petrol] = 250.25
    ..hasRecords = true;
  // January 2026 (months[0]) stays empty (hasRecords = false)

  return YearData(
    year: 2026,
    months: months,
    income: [
      IncomeRow(
        paymentId: 101,
        date: DateTime(2026, 12, 20),
        amount: 1200.50,
        customerName: 'Aina',
      ),
    ],
    expenses: [
      ExpenseRow(
        id: 1,
        date: DateTime(2026, 12, 18),
        typeLabel: 'Petrol',
        amount: 250.25,
      ),
    ],
    salaries: const [
      SalaryRow(month: 12, workerId: 1, jobs: 10, total: 400.00),
    ],
  );
}

void main() {
  // ---------------------------------------------------------------------------
  // TC-FIN-02 (FR-14): Shows statement summary and handles empty month
  // ---------------------------------------------------------------------------
  testWidgets(
    'TC-FIN-02 (FR-14): Displays profit statement for Dec and empty state for Jan',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final sampleData = _buildSampleYearData();

      final container = ProviderContainer(
        overrides: [
          cashFlowYearDataProvider.overrideWith((ref) async => sampleData),
          cashFlowMissingAdvanceWarningsProvider.overrideWith(
                (ref) async => const [],
          ),
        ],
      );
      addTearDown(container.dispose);

      // (a) December 2026 with records
      container.read(cashFlowDayProvider.notifier).set(DateTime(2026, 12, 1));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: MonthlyCashFlowPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Net Cash Flow · Profit'), findsOneWidget);
      expect(find.text('RM 550.25'), findsOneWidget);
      expect(find.text('RM 1,200.50'), findsOneWidget);
      expect(find.text('RM 650.25'), findsOneWidget);

      // Expand Cash Flow Statement section
      await tester.tap(find.text('Cash flow statement'));
      await tester.pumpAndSettle();

      expect(find.text('Service income (paid bookings)'), findsOneWidget);
      expect(find.text('Petrol'), findsOneWidget);
      expect(find.text('Staff Salaries'), findsOneWidget);
      expect(find.text('Net Profit'), findsOneWidget);

      // (b) Switch to empty month: January 2026
      container.read(cashFlowDayProvider.notifier).set(DateTime(2026, 1, 1));
      await tester.pumpAndSettle();

      expect(
        find.text('No financial records are available for this month.'),
        findsOneWidget,
      );

      debugPrint('TC-FIN-02 (FR-14): PASSED');
    },
  );

  // ---------------------------------------------------------------------------
  // TC-FIN-04 (FR-15): Disabled while loading, cancel dialog, and error SnackBar
  // ---------------------------------------------------------------------------
  testWidgets(
    'TC-FIN-04 (FR-15): Disables Excel while loading, handles cancel, and shows error SnackBar',
        (tester) async {
      final completer = Completer<YearData>();
      final tempFile = File('${Directory.systemTemp.path}/Cash_Flow_2026-12.xlsx');
      addTearDown(() async {
        if (await tempFile.exists()) await tempFile.delete();
      });

      final container = ProviderContainer(
        overrides: [
          cashFlowYearDataProvider.overrideWith((ref) => completer.future),
          cashFlowMissingAdvanceWarningsProvider.overrideWith(
                (ref) async => const [],
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(cashFlowDayProvider.notifier).set(DateTime(2026, 12, 1));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: MonthlyCashFlowPage()),
        ),
      );
      await tester.pump();

      // (a) While data is loading (data == null), Excel icon button is disabled
      final excelIcon = find.byIcon(Icons.table_chart_outlined);
      expect(excelIcon, findsOneWidget);
      final excelButton = tester.widget<IconButton>(
        find.ancestor(of: excelIcon, matching: find.byType(IconButton)),
      );
      expect(excelButton.onPressed, isNull);

      // Complete loading, then open and dismiss the Export Excel dialog
      completer.complete(_buildSampleYearData());
      await tester.pumpAndSettle();

      await tester.tap(excelIcon);
      await tester.pumpAndSettle();

      // (b) Dialog opens; dismissing outside stops export with no error
      expect(find.text('Export Excel'), findsOneWidget);
      expect(
        find.text('Would you like to include receipt photos?'),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(find.text('Export Excel'), findsNothing);
      expect(find.text('The Excel file could not be created.'), findsNothing);

      // (c) Error path: in headless flutter_test, share_plus throws
      // MissingPluginException inside _exportExcel(), exercising the catch block.
      await tester.tap(excelIcon);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Without Photos'));

      const errorText = 'The Excel file could not be created.';
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        if (find.text(errorText).evaluate().isNotEmpty) break;
      }

      expect(find.text(errorText), findsOneWidget);

      debugPrint('TC-FIN-04 (FR-15): PASSED');
    },
  );
}