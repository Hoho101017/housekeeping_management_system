import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';

/// What the AI (or the local parser) understood from a receipt.
/// Any field can be null -> the admin fills it in manually (FR-AI-01, alt. 2).
class ReceiptExtraction {
  const ReceiptExtraction({
    this.type,
    this.amount,
    this.date,
    this.receiptNumber,
    this.source = 'local',
  });

  final ExpenseType? type;
  final double? amount;
  final DateTime? date;
  final String? receiptNumber;

  /// 'local' = on-device parser, 'ai' = Supabase Edge Function + Groq.
  final String source;

  List<String> get missingFields => [
        if (type == null) 'expense type',
        if (amount == null) 'amount',
        if (date == null) 'date',
      ];

  bool get isComplete => missingFields.isEmpty;
}

/// Receipt photo is blank / unreadable.
class UnreadableReceiptException implements Exception {
  const UnreadableReceiptException();
  @override
  String toString() => 'The receipt could not be read.';
}

/// The AI service is down / offline / not deployed.
class ReceiptAiUnavailableException implements Exception {
  const ReceiptAiUnavailableException([this.detail]);
  final String? detail;
  @override
  String toString() => 'The AI service is unavailable. ${detail ?? ''}'.trim();
}

/// Anything that can turn OCR text into a [ReceiptExtraction].
/// Swap implementations in [receiptAiServiceProvider] – the UI never changes.
abstract class ReceiptAiService {
  Future<ReceiptExtraction> extract(String ocrText);
}
