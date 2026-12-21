import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/core/constants/ai_config.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/services/receipt_extraction.dart';

/// Step 4-5 of FR-AI-01: OCR text -> Supabase Edge Function -> Groq -> JSON.
/// The Groq key lives ONLY in the edge function (NFR-AI-01), never in the app.
class SupabaseReceiptAiService implements ReceiptAiService {
  SupabaseReceiptAiService(this._client);

  final SupabaseClient _client;


// Calls the Supabase Edge Function and converts its response.
  @override
  Future<ReceiptExtraction> extract(String ocrText) async {
    try {
      print('AI STEP 1: Calling scan-receipt');

      // Send OCR text to Supabase Edge Function.
      final res = await _client.functions
          .invoke(
        AiConfig.edgeFunctionName,
        body: {'text': ocrText},
      )
          .timeout(const Duration(seconds: 20));

      print('AI STEP 2: Function response received');
      print('AI RESPONSE: ${res.data}');

      final data = res.data;

      // Make sure the response is a JSON object.
      if (data is! Map) {
        throw const ReceiptAiUnavailableException(
          'Unexpected response format.',
        );
      }

      // Extract the values returned by Groq.
      final amountRaw = data['amount'];
      final dateRaw = data['date'];

      final result = ReceiptExtraction(
        type: ExpenseType.fromDb(data['expense_type'] as String?),
        amount: amountRaw is num
            ? amountRaw.toDouble()
            : double.tryParse('$amountRaw'),
        date: dateRaw is String
            ? DateTime.tryParse(dateRaw)
            : null,
        receiptNumber: data['receipt_num'] as String?,
        source: 'ai',
      );

      print('AI STEP 3: Receipt extraction successful');

      return result;
    } on ReceiptAiUnavailableException {
      rethrow;
    } on FunctionException catch (e, stackTrace) {
      // Show the actual Supabase Edge Function error.
      print('AI FUNCTION ERROR: $e');
      print('AI FUNCTION STACK: $stackTrace');

      throw ReceiptAiUnavailableException(
        'Supabase Function Error: $e',
      );
    } on SocketException catch (e) {
      print('AI NETWORK ERROR: $e');

      throw const ReceiptAiUnavailableException(
        'No internet connection.',
      );
    } catch (e, stackTrace) {
      // Reveal unexpected errors instead of hiding them.
      print('AI UNKNOWN ERROR: $e');
      print('AI UNKNOWN STACK: $stackTrace');

      throw ReceiptAiUnavailableException(
        'AI processing failed: $e',
      );
    }
  }

}
