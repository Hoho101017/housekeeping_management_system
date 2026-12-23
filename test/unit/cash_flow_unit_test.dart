import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeping_management_system/features/finance/data/cash_flow.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/services/report_exporter.dart';

YearData _buildSampleYearData() {
  final months = List.generate(12, (_) => MonthTotals());

  // (a) December 2026 - Profit month (index 11)
  months[11]
    ..income = 1200.50
    ..businessExpenses = 250.25
    ..salary = 400.00
    ..byType[ExpenseType.petrol] = 250.25
    ..hasRecords = true;

  // (b) November 2026 - Deficit month (index 10)
  months[10]
    ..income = 100.00
    ..businessExpenses = 80.00
    ..salary = 120.00
    ..hasRecords = true;

  return YearData(
    year: 2026,
    months: months,
    income: [
      // Same paymentId on same day -> merges into RM 200.00
      IncomeRow(
        paymentId: 101,
        date: DateTime(2026, 12, 20),
        amount: 120.00,
        customerName: 'Aina',
      ),
      IncomeRow(
        paymentId: 101,
        date: DateTime(2026, 12, 20),
        amount: 80.00,
        customerName: 'Aina',
      ),
      IncomeRow(
        paymentId: 102,
        date: DateTime(2026, 12, 15),
        amount: 1000.50,
        customerName: 'Bala',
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

// Reads a single XML file from the generated .xlsx (ZIP) bytes using dart:io only.
String _readZipEntryUtf8(List<int> bytes, String targetEntry) {
  final uint8 = Uint8List.fromList(bytes);
  final data = ByteData.sublistView(uint8);

  var eocd = -1;
  final minOffset = uint8.length - 65557 < 0 ? 0 : uint8.length - 65557;
  for (var i = uint8.length - 22; i >= minOffset; i--) {
    if (data.getUint32(i, Endian.little) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd == -1) {
    throw const FormatException('Invalid .xlsx archive (EOCD not found).');
  }

  final totalEntries = data.getUint16(eocd + 10, Endian.little);
  var pos = data.getUint32(eocd + 16, Endian.little);

  for (var i = 0; i < totalEntries; i++) {
    if (data.getUint32(pos, Endian.little) != 0x02014b50) break;
    final method = data.getUint16(pos + 10, Endian.little);
    final compSize = data.getUint32(pos + 20, Endian.little);
    final nameLen = data.getUint16(pos + 28, Endian.little);
    final extraLen = data.getUint16(pos + 30, Endian.little);
    final commentLen = data.getUint16(pos + 32, Endian.little);
    final localOff = data.getUint32(pos + 42, Endian.little);

    final name = utf8.decode(uint8.sublist(pos + 46, pos + 46 + nameLen));
    if (name == targetEntry) {
      final lNameLen = data.getUint16(localOff + 26, Endian.little);
      final lExtraLen = data.getUint16(localOff + 28, Endian.little);
      final start = localOff + 30 + lNameLen + lExtraLen;
      final payload = uint8.sublist(start, start + compSize);
      return method == 0
          ? utf8.decode(payload)
          : utf8.decode(ZLibCodec(raw: true).decode(payload));
    }

    pos += 46 + nameLen + extraLen + commentLen;
  }

  throw StateError('Entry $targetEntry not found in .xlsx archive.');
}

void main() {
  // ---------------------------------------------------------------------------
  // TC-FIN-01 (FR-14): Monthly cash flow totals (profit, deficit, split payment)
  // ---------------------------------------------------------------------------
  test(
    'TC-FIN-01 (FR-14): Calculates profit, deficit, and merges split payments',
        () {
      final yearData = _buildSampleYearData();

      final dec = yearData.months[11];
      expect(dec.income, closeTo(1200.50, 0.0001));
      expect(dec.expenses, closeTo(650.25, 0.0001)); // 250.25 + 400.00
      expect(dec.net, closeTo(550.25, 0.0001)); // 1200.50 - 650.25

      final decGroups = yearData.dailyGroups(12);
      expect(decGroups, hasLength(3)); // Dec 20, Dec 18, Dec 15 (newest first)
      expect(decGroups[0].date, DateTime(2026, 12, 20));
      expect(decGroups[0].entries, hasLength(1));
      expect(decGroups[0].entries.single.paymentId, 101);
      expect(decGroups[0].entries.single.amount, closeTo(200.00, 0.0001));

      final nov = yearData.months[10];
      expect(nov.income, closeTo(100.00, 0.0001));
      expect(nov.expenses, closeTo(200.00, 0.0001)); // 80.00 + 120.00
      expect(nov.net, closeTo(-100.00, 0.0001)); // 100.00 - 200.00

      debugPrint('TC-FIN-01 (FR-14): PASSED');
    },
  );

  // ---------------------------------------------------------------------------
  // TC-FIN-03 (FR-15): Excel workbook sheets & totals (monthly/annual/photos)
  // ---------------------------------------------------------------------------
  test(
    'TC-FIN-03 (FR-15): Builds valid .xlsx workbooks with expected sheets and totals',
        () async {
      final yearData = _buildSampleYearData();

      // 1) Monthly without photos -> 4 sheets
      final monthlyBytes = await ReportExporter.buildExcel(
        yearData,
        12,
        annual: false,
        includePhotos: false,
      );
      expect(monthlyBytes.length, greaterThan(4));
      expect(monthlyBytes.sublist(0, 2), [0x50, 0x4B]); // ZIP 'PK' header

      final monthlyWorkbook = _readZipEntryUtf8(monthlyBytes, 'xl/workbook.xml');
      expect(monthlyWorkbook, contains('name="Summary"'));
      expect(monthlyWorkbook, contains('name="Income"'));
      expect(monthlyWorkbook, contains('name="Business Expenses"'));
      expect(monthlyWorkbook, contains('name="Salaries"'));
      expect(monthlyWorkbook, isNot(contains('name="Receipt Photos"')));
      expect(monthlyWorkbook, isNot(contains('name="Monthly"')));

      final summaryXml = _readZipEntryUtf8(
        monthlyBytes,
        'xl/worksheets/sheet1.xml',
      );
      expect(summaryXml, contains('1200.5'));
      expect(summaryXml, contains('650.25'));
      expect(summaryXml, contains('550.25'));

      // 2) Monthly with photos (no image path -> no Supabase call) -> adds Receipt Photos
      final photoBytes = await ReportExporter.buildExcel(
        yearData,
        12,
        annual: false,
        includePhotos: true,
      );
      final photoWorkbook = _readZipEntryUtf8(photoBytes, 'xl/workbook.xml');
      expect(photoWorkbook, contains('name="Receipt Photos"'));
      expect(photoWorkbook, isNot(contains('name="Monthly"')));

      // 3) Annual without photos -> adds Monthly breakdown sheet
      final annualBytes = await ReportExporter.buildExcel(
        yearData,
        12,
        annual: true,
        includePhotos: false,
      );
      final annualWorkbook = _readZipEntryUtf8(annualBytes, 'xl/workbook.xml');
      expect(annualWorkbook, contains('name="Monthly"'));
      expect(annualWorkbook, isNot(contains('name="Receipt Photos"')));

      debugPrint('TC-FIN-03 (FR-15 Excel workbook generation): PASSED');
    },
  );
}