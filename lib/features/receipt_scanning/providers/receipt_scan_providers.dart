import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/core/constants/ai_config.dart';
import 'package:housekeeping_management_system/services/local_receipt_parser.dart';
import 'package:housekeeping_management_system/services/receipt_extraction.dart';
import 'package:housekeeping_management_system/services/receipt_ocr_service.dart';
import 'package:housekeeping_management_system/services/supabase_receipt_ai_service.dart';

final receiptOcrServiceProvider = Provider<ReceiptOcrService>(
  (ref) => ReceiptOcrService(),
);

/// <<< THIS is the one place that decides which "AI" is used. >>>
/// Change AiConfig.useSupabaseEdgeFunction when your edge function is live.

// Check which receipt AI service is being used.
final receiptAiServiceProvider = Provider<ReceiptAiService>((ref) {
  debugPrint('AI CONFIG: ${AiConfig.useSupabaseEdgeFunction}');

  if (AiConfig.useSupabaseEdgeFunction) {
    debugPrint('AI SERVICE: SupabaseReceiptAiService');

    return SupabaseReceiptAiService(Supabase.instance.client);
  }

  debugPrint('AI SERVICE: LocalReceiptParser');

  return LocalReceiptParser();
});
