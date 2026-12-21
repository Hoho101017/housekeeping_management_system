import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/services/receipt_extraction.dart';

/// Rule-based fallback so the screen works BEFORE Supabase/Groq is connected.
/// (The SRS prefers AI because receipts vary a lot – this is only a stand-in.)
class LocalReceiptParser implements ReceiptAiService {
  @override
  Future<ReceiptExtraction> extract(String ocrText) async {
    final text = ocrText;
    final lower = text.toLowerCase();
    return ReceiptExtraction(
      type: _type(lower),
      amount: _amount(text),
      date: _date(text),
      receiptNumber: _receiptNo(text),
      source: 'local',
    );
  }

  // ---------- type ----------
  // Keywords used to identify expense categories from receipt OCR text.
  static const _keywords = <ExpenseType, List<String>>{
    ExpenseType.petrol: [
      'petrol',
      'petronas',
      'shell',
      'petron',
      'caltex',
      'bhp',
      'ron95',
      'ron 95',
      'ron97',
      'diesel',
      'fuel',
      'petros',
    ],

    ExpenseType.utilities: [
      'sarawak energy',
      'electricity',
      'elektrik',
      'water bill',
      'internet',
      'telephone',
      'broadband',
      'Digi',
      'Celcom',
      'UMobile',
      'Maxis',
      'Unifi',
    ],

    ExpenseType.rental: ['rental', 'rent ', 'sewa', 'tenancy'],

    // Transportation expenses.
    ExpenseType.transportation: [
      'toll',
      'plus',
      "Pay & Go",
      "Coupon",
      "Council",
      "Parking",
      "Compounds",
      'tng',
      'grab',
      'parking',
      'taxi',
      'bus',
      'transport',
    ],

    // Staff meals and company activities.
    ExpenseType.staffWelfare: [
      'team building',
      'teambuilding',
      'restaurant',
      'food',
      'meal',
      'lunch',
      'dinner',
      'breakfast',
      'restaurant',
      'cafe',
      'coffee',
      'food',
      'meal',
      'lunch',
      'dinner',
      'breakfast',
      'mcdonald',
      'kfc',
      'pizza',
      'kopitiam',
      'grab food',
      'Nasi',
      'Mee',
      'Goreng',
      '炒面',
    ],

    // Company equipment and vehicle repairs.
    ExpenseType.maintenanceRepair: [
      'maintenance',
      'repair',
      'servicing',
      'service',
      'spare parts',
    ],

    // Office stationery and administrative expenses.
    ExpenseType.officeExpenses: [
      'stationery',
      'printing',
      'photocopy',
      'paper',
      'office supplies',
      'printer ink',
      'envelope',
      "A4 Paper",
      "Pen",
    ],
  };

  ExpenseType? _type(String lower) {
    ExpenseType? best;
    var bestHits = 0;
    _keywords.forEach((type, words) {
      final hits = words.where(lower.contains).length;
      if (hits > bestHits) {
        best = type;
        bestHits = hits;
      }
    });
    return best;
  }

  // ---------- amount ----------
  static final _money = RegExp(r'(\d{1,3}(?:,\d{3})*|\d+)\.(\d{2})\b');

  double? _amount(String text) {
    final lines = text.split(RegExp(r'[\r\n]+'));
    const keys = [
      'Total',
      'TOTAL',
      'grand total',
      'total amount',
      'amount due',
      'total',
      'jumlah',
      'amount',
      'net',
      '总和',
    ];

    // 1) numbers on / right after a "total"-like line
    for (final key in keys) {
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].toLowerCase().contains(key)) continue;
        if (lines[i].toLowerCase().contains('subtotal')) continue;
        final found = _numbersIn(
          '${lines[i]} ${i + 1 < lines.length ? lines[i + 1] : ''}',
        );
        if (found.isNotEmpty) return found.reduce((a, b) => a > b ? a : b);
      }
    }
    // 2) fall back to the biggest money-looking number on the receipt
    final all = _numbersIn(text);
    if (all.isEmpty) return null;
    return all.reduce((a, b) => a > b ? a : b);
  }

  List<double> _numbersIn(String s) => _money
      .allMatches(s)
      .map((m) => double.tryParse(m.group(0)!.replaceAll(',', '')))
      .whereType<double>()
      .where((v) => v > 0)
      .toList();

  // ---------- date ----------
  static const _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  DateTime? _date(String text) {
    // 2026-12-14 or 2026/12/14
    var m = RegExp(r'\b(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b')
        .firstMatch(text);
    if (m != null) {
      return _mk(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
    }
    // 14/12/2026, 14-12-26
    m = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b').firstMatch(text);
    if (m != null) {
      var y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      return _mk(y, int.parse(m.group(2)!), int.parse(m.group(1)!));
    }
    // 14 Dec 2026
    m = RegExp(r'\b(\d{1,2})\s+([A-Za-z]{3})[a-z]*\.?,?\s+(\d{2,4})\b')
        .firstMatch(text);
    if (m != null) {
      final mon = _months[m.group(2)!.toLowerCase()];
      var y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      if (mon != null) return _mk(y, mon, int.parse(m.group(1)!));
    }
    return null;
  }

  DateTime? _mk(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    return dt.month == m ? dt : null; // rejects e.g. 31 Feb
  }

  // ---------- receipt no ----------
  String? _receiptNo(String text) {
    final m = RegExp(
      r'(?:receipt|invoice|Invoice No|Invoice No.|No.|inv|bill|doc(?:ument)?|trans(?:action)?)\s*(?:no|num|number|#)\.?\s*[:#]?\s*([A-Za-z0-9\-/]{4,})',
      caseSensitive: false,
    ).firstMatch(text);
    return m?.group(1);
  }
}
