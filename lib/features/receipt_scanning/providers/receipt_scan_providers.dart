import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/ai_config.dart';
import '../data/local_receipt_parser.dart';
import '../data/receipt_extraction.dart';
import '../data/receipt_ocr_service.dart';
import '../data/supabase_receipt_ai_service.dart';

final receiptOcrServiceProvider = Provider<ReceiptOcrService>(
  (ref) => ReceiptOcrService(),
);

/// <<< THIS is the one place that decides which "AI" is used. >>>
/// Change AiConfig.useSupabaseEdgeFunction when your edge function is live.

// Check which receipt AI service is being used.
final receiptAiServiceProvider = Provider<ReceiptAiService>((ref) {
  print('AI CONFIG: ${AiConfig.useSupabaseEdgeFunction}');

  if (AiConfig.useSupabaseEdgeFunction) {
    print('AI SERVICE: SupabaseReceiptAiService');

    return SupabaseReceiptAiService(
      Supabase.instance.client,
    );
  }

  print('AI SERVICE: LocalReceiptParser');

  return LocalReceiptParser();
});
