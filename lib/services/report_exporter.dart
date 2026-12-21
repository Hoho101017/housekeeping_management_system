import 'dart:io';
import 'dart:typed_data';

// Syncfusion creates Excel workbooks and embeds receipt images.
import 'package:syncfusion_flutter_xlsio/xlsio.dart';

// Supabase downloads the original receipt image bytes.
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';


import 'package:housekeeping_management_system/features/finance/data/cash_flow.dart';

/// Builds the monthly statement (PDF, FR-14) and the Excel export (FR-15),
/// then opens the phone's share sheet (save to Files / Drive / WhatsApp / email).
class ReportExporter {
  static final _money = NumberFormat('#,##0.00');
  static String rm(double v) => 'RM ${_money.format(v)}';

  static String _monthName(int year, int month) =>
      DateFormat('MMMM yyyy').format(DateTime(year, month));

  // Expense lines for one month: business categories + salaries.
  static List<MapEntry<String, double>> expenseLines(MonthTotals m) {
    final cats = m.byType.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in cats) MapEntry(e.key.label, e.value),
      if (m.salary > 0) MapEntry('Staff Salaries', m.salary),
    ];
  }

  // ------------------------------------------------------------ PDF
  // Generate a daily, monthly or annual cash flow statement.
  static Future<Uint8List> buildStatementPdf(
      YearData d,
      int month, {
        bool annual = false,
        DateTime? day,
      }) async {
    // If a specific day is provided, generate the Daily PDF.
    if (day != null) {
      return _buildDailyStatementPdf(d, day);
    }

    // Keep the existing Monthly and Annual calculations unchanged.
    final m = annual ? d.yearTotals : d.months[month - 1];
    final isProfit = m.net >= 0;
    final doc = pw.Document();

    pw.Widget line(String label, String value, {bool bold = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                label,
                style: pw.TextStyle(
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ],
          ),
        );

    pw.Widget heading(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 4),
      child: pw.Text(
        t,
        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
      ),
    );

    pw.Widget row4(String a, String b, String c, String e, {bool bold = false}) {
      final st = pw.TextStyle(
        fontSize: 10,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      );
      pw.Widget cell(String x, int flex, pw.TextAlign al) => pw.Expanded(
        flex: flex,
        child: pw.Text(x, style: st, textAlign: al),
      );
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          children: [
            cell(a, 3, pw.TextAlign.left),
            cell(b, 3, pw.TextAlign.right),
            cell(c, 3, pw.TextAlign.right),
            cell(e, 3, pw.TextAlign.right),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        margin: const pw.EdgeInsets.all(32),
        build: (_) => [
          pw.Text(
            annual ? 'Annual Cash Flow Statement' : 'Monthly Cash Flow Statement',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(annual ? '${d.year}' : _monthName(d.year, month)),
          pw.Divider(),

          heading('Income'),
          line('Service income (paid bookings)', rm(m.income)),
          line('Total Income', rm(m.income), bold: true),

          heading('Expenses'),
          if (expenseLines(m).isEmpty) line('No expenses recorded', rm(0)),
          for (final e in expenseLines(m)) line(e.key, rm(e.value)),
          pw.Divider(),
          line('Total Expenses', rm(m.expenses), bold: true),

          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: isProfit ? pdf.PdfColors.green100 : pdf.PdfColors.red100,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: line(
              'Net Cash Flow (${isProfit ? 'Profit' : 'Deficit'})',
              rm(m.net),
              bold: true,
            ),
          ),

          if (annual) ...[
            heading('Month by Month'),
            row4('Month', 'Income', 'Expenses', 'Net', bold: true),
            pw.Divider(),
            for (var i = 0; i < 12; i++)
              if (d.months[i].hasRecords)
                row4(
                  DateFormat('MMMM').format(DateTime(d.year, i + 1)),
                  rm(d.months[i].income),
                  rm(d.months[i].expenses),
                  rm(d.months[i].net),
                ),
          ] else ...[
            heading('Annual Summary ${d.year}'),
            line('Annual income', rm(d.annualIncome)),
            line('Annual expenses', rm(d.annualExpenses)),
            line(
              d.annualNet >= 0 ? 'Annual net profit' : 'Annual net deficit',
              rm(d.annualNet),
              bold: true,
            ),
          ],
          pw.SizedBox(height: 16),
          pw.Text(
            'Generated on ${DateFormat('d MMM yyyy').format(DateTime.now())}',
            style: const pw.TextStyle(fontSize: 9, color: pdf.PdfColors.grey700),
          ),
        ],
      ),
    );
    return doc.save();
  }
  // ------------------------------------------------------------
// DAILY PDF
// Generates a statement containing transactions from ONE selected day.
  static Future<Uint8List> _buildDailyStatementPdf(
      YearData d,
      DateTime selectedDay,
      ) async {
    // Compare calendar dates without considering the time component.
    bool isSameDay(DateTime a, DateTime b) {
      return a.year == b.year &&
          a.month == b.month &&
          a.day == b.day;
    }

    // Retrieve only income records from the selected day.
    final dailyIncome = d.income
        .where((r) => isSameDay(r.date, selectedDay))
        .toList();

    // Retrieve only business expenses from the selected day.
    final dailyExpenses = d.expenses
        .where((r) => isSameDay(r.date, selectedDay))
        .toList();

    // Calculate the selected day's financial totals.
    final totalIncome = dailyIncome.fold<double>(
      0,
          (sum, r) => sum + r.amount,
    );

    final totalExpenses = dailyExpenses.fold<double>(
      0,
          (sum, r) => sum + r.amount,
    );

    final net = totalIncome - totalExpenses;
    final isProfit = net >= 0;

    final doc = pw.Document();

    // Reusable PDF row for displaying labels and amounts.
    pw.Widget line(
        String label,
        String value, {
          bool bold = false,
        }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: pw.TextStyle(
                  fontWeight: bold
                      ? pw.FontWeight.bold
                      : pw.FontWeight.normal,
                ),
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontWeight: bold
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
              ),
            ),
          ],
        ),
      );
    }

    // Reusable section heading.
    pw.Widget heading(String title) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      );
    }

    // Build the Daily PDF document.
    doc.addPage(
      pw.MultiPage(
        margin: const pw.EdgeInsets.all(32),
        build: (_) => [
          // Document title and selected date.
          pw.Text(
            'Daily Cash Flow Statement',
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(DateFormat('EEEE, d MMMM yyyy').format(selectedDay)),
          pw.Divider(),

          // Income transactions for the selected day.
          heading('Income'),

          if (dailyIncome.isEmpty)
            line('No income recorded', rm(0)),

          for (final r in dailyIncome)
            line(
              'Payment #${r.paymentId} · ${r.customerName}',
              rm(r.amount),
            ),

          line(
            'Total Income',
            rm(totalIncome),
            bold: true,
          ),

          pw.Divider(),

          // Business expense transactions for the selected day.
          heading('Business Expenses'),

          if (dailyExpenses.isEmpty)
            line('No expenses recorded', rm(0)),

          for (final r in dailyExpenses)
            line(
              r.description == null || r.description!.trim().isEmpty
                  ? r.typeLabel
                  : '${r.typeLabel} · ${r.description}',
              rm(r.amount),
            ),

          line(
            'Total Expenses',
            rm(totalExpenses),
            bold: true,
          ),

          pw.SizedBox(height: 12),

          // Display the daily net cash flow.
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: isProfit
                  ? pdf.PdfColors.green100
                  : pdf.PdfColors.red100,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: line(
              'Net Cash Flow (${isProfit ? 'Profit' : 'Deficit'})',
              rm(net),
              bold: true,
            ),
          ),

          pw.SizedBox(height: 16),

          // Record the PDF generation date.
          pw.Text(
            'Generated on ${DateFormat('d MMM yyyy').format(DateTime.now())}',
            style: const pw.TextStyle(
              fontSize: 9,
              color: pdf.PdfColors.grey700,
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }
  // ---------------------------------------------------------- Excel
  // Generates financial records and optionally embeds receipt photos.
  static Future<List<int>> buildExcel(
      YearData d,
      int month, {
        bool annual = false,
        bool includePhotos = false,
      }) async {
    // Select the monthly or annual financial totals.
    final m = annual ? d.yearTotals : d.months[month - 1];
    final day = DateFormat('yyyy-MM-dd');

    // Create a workbook and rename its default worksheet.
    final workbook = Workbook();
    final summary = workbook.worksheets[0];
    summary.name = 'Summary';

    try {
      // Create the remaining financial worksheets.
      final incomeSheet = workbook.worksheets.addWithName('Income');
      final expenseSheet =
      workbook.worksheets.addWithName('Business Expenses');
      final salarySheet = workbook.worksheets.addWithName('Salaries');

      // Create the receipt worksheet only when photos are requested.
      final Worksheet? photoSheet = includePhotos
          ? workbook.worksheets.addWithName('Receipt Photos')
          : null;

      // Set up the Summary worksheet.
      summary.getRangeByName('A1').setText(
        annual ? 'Annual Cash Flow Statement' : 'Monthly Cash Flow Statement',
      );
      summary.getRangeByName('B1').setText(
        annual ? '${d.year}' : _monthName(d.year, month),
      );

      summary.getRangeByName('A3').setText('Total Income');
      summary.getRangeByName('B3').setNumber(m.income);

      var summaryRow = 4;

      // Add each expense category to the Summary worksheet.
      for (final e in expenseLines(m)) {
        summary.getRangeByIndex(summaryRow, 1).setText('  ${e.key}');
        summary.getRangeByIndex(summaryRow, 2).setNumber(e.value);
        summaryRow++;
      }

      summary.getRangeByIndex(summaryRow, 1).setText('Total Expenses');
      summary.getRangeByIndex(summaryRow, 2).setNumber(m.expenses);
      summaryRow++;

      summary.getRangeByIndex(summaryRow, 1).setText(
        m.net >= 0 ? 'Net Profit' : 'Net Deficit',
      );
      summary.getRangeByIndex(summaryRow, 2).setNumber(m.net);

      // Set up the Income worksheet.
      incomeSheet.getRangeByName('A1:C1').setText('Payment ID');
      incomeSheet.getRangeByName('B1').setText('Payment Date');
      incomeSheet.getRangeByName('C1').setText('Amount (RM)');

      var incomeRow = 2;

      for (final r in d.income.where(
            (r) => annual || r.date.month == month,
      )) {
        incomeSheet.getRangeByIndex(incomeRow, 1).setNumber(
          r.paymentId.toDouble(),
        );
        incomeSheet.getRangeByIndex(incomeRow, 2).setText(day.format(r.date));
        incomeSheet.getRangeByIndex(incomeRow, 3).setNumber(r.amount);
        incomeRow++;
      }

      // Set up the Business Expenses worksheet.
      expenseSheet.getRangeByIndex(1, 1).setText('Date');
      expenseSheet.getRangeByIndex(1, 2).setText('Type');
      expenseSheet.getRangeByIndex(1, 3).setText('Receipt No.');
      expenseSheet.getRangeByIndex(1, 4).setText('Amount (RM)');
      expenseSheet.getRangeByIndex(1, 5).setText('Receipt Photo');

      // Set the thumbnail column width.
      expenseSheet.setColumnWidthInPixels(5, 140);

      // Prepare the Receipt Photos worksheet.
      if (photoSheet != null) {
        photoSheet.getRangeByName('A1').setText('Receipt Photos');
        photoSheet.getRangeByName('A2').setText(
          'Click a thumbnail in Business Expenses to jump to its original image.',
        );
        photoSheet.setColumnWidthInPixels(1, 400);
      }

      var expenseRow = 2;
      var photoRow = 4;

      // Export expense records and optionally download their receipt images.
      for (final r in d.expenses.where(
            (r) => annual || r.date.month == month,
      )) {
        expenseSheet.getRangeByIndex(expenseRow, 1).setText(
          day.format(r.date),
        );
        expenseSheet.getRangeByIndex(expenseRow, 2).setText(r.typeLabel);
        expenseSheet.getRangeByIndex(expenseRow, 3).setText(
          r.receiptNumber ?? '',
        );
        expenseSheet.getRangeByIndex(expenseRow, 4).setNumber(r.amount);

        if (includePhotos && photoSheet != null) {
          final imagePath = r.receiptImage;

          if (imagePath != null && imagePath.trim().isNotEmpty) {
            try {
              // Download the original image from the private Supabase bucket.
              final imageBytes = await Supabase.instance.client.storage
                  .from('receipts')
                  .download(imagePath);

              // Add the original receipt to the Receipt Photos worksheet.
              photoSheet.getRangeByIndex(photoRow, 1).setText(
                'Expense ID: ${r.id} | '
                    '${r.typeLabel} | '
                    '${day.format(r.date)} | '
                    'RM ${r.amount.toStringAsFixed(2)}',
              );

              final fullPicture = photoSheet.pictures.addStream(
                photoRow + 1,
                1,
                imageBytes,
              );

              // Display a larger version of the original image.
              fullPicture.width = 360;
              fullPicture.height = 270;

              // Make the thumbnail row large enough to display the image.
              photoSheet.setRowHeightInPixels(photoRow + 1, 280.0);

              // Add a smaller thumbnail to the matching expense row.
              final thumbnail = expenseSheet.pictures.addStream(
                expenseRow,
                5,
                imageBytes,
              );

              thumbnail.width = 120;
              thumbnail.height = 90;

              expenseSheet.setRowHeightInPixels(expenseRow, 100.0);

              // Clicking the thumbnail jumps to its full-size image.
              final hyperlink = expenseSheet.hyperlinks.addImage(
                thumbnail,
                HyperlinkType.workbook,
                "'Receipt Photos'!A${photoRow + 1}",
              );

              hyperlink.screenTip = 'Click to view the larger receipt image';

              // Leave space for the next receipt.
              photoRow += 20;
            } catch (e) {
              // Keep the financial record even if its image cannot be loaded.
              expenseSheet.getRangeByIndex(expenseRow, 5).setText(
                'Image unavailable',
              );
            }
          } else {
            expenseSheet.getRangeByIndex(expenseRow, 5).setText(
              'No receipt image',
            );
          }
        }

        expenseRow++;
      }

      // Set up the Salaries worksheet.
      salarySheet.getRangeByIndex(1, 1).setText('Worker ID');
      salarySheet.getRangeByIndex(1, 2).setText('Total Jobs');
      salarySheet.getRangeByIndex(1, 3).setText('Total Salary (RM)');

      var salaryRow = 2;

      for (final r in d.salaries.where(
            (r) => annual || r.month == month,
      )) {
        // Convert integer values to double for setNumber().
        salarySheet.getRangeByIndex(salaryRow, 1).setNumber(
          r.workerId.toDouble(),
        );

        salarySheet.getRangeByIndex(salaryRow, 2).setNumber(
          r.jobs.toDouble(),
        );
        salarySheet.getRangeByIndex(salaryRow, 3).setNumber(r.total);
        salaryRow++;
      }

      // Add the monthly breakdown only for annual exports.
      if (annual) {
        final monthlySheet = workbook.worksheets.addWithName('Monthly');

        monthlySheet.getRangeByIndex(1, 1).setText('Month');
        monthlySheet.getRangeByIndex(1, 2).setText('Income (RM)');
        monthlySheet.getRangeByIndex(1, 3).setText(
          'Business Expenses (RM)',
        );
        monthlySheet.getRangeByIndex(1, 4).setText('Salaries (RM)');
        monthlySheet.getRangeByIndex(1, 5).setText('Net (RM)');

        for (var i = 0; i < 12; i++) {
          final x = d.months[i];
          final row = i + 2;

          monthlySheet.getRangeByIndex(row, 1).setText(
            DateFormat('MMMM').format(DateTime(d.year, i + 1)),
          );
          monthlySheet.getRangeByIndex(row, 2).setNumber(x.income);
          monthlySheet.getRangeByIndex(row, 3).setNumber(
            x.businessExpenses,
          );
          monthlySheet.getRangeByIndex(row, 4).setNumber(x.salary);
          monthlySheet.getRangeByIndex(row, 5).setNumber(x.net);
        }
      }

      // Save the workbook and return its Excel bytes.
      return await workbook.save();
    } finally {
      // Release workbook resources even if exporting fails.
      workbook.dispose();
    }
  }

  // ---------------------------------------------------------- share
  static Future<void> shareBytes({
    required String fileName,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: fileName,
      ),
    );
  }
}
