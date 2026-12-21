/// One place to switch the receipt AI on/off.
///
/// false -> the app uses the built-in LocalReceiptParser (works offline, no
///          Supabase setup needed, good for testing the screens today).
/// true  -> the app sends the OCR text to the Supabase Edge Function
///          `scan-receipt`, which calls Groq (see supabase/functions).
///
/// Flip this to true AFTER you have deployed the edge function.
class AiConfig {
  static const bool useSupabaseEdgeFunction = true;

  /// Name of the deployed Supabase Edge Function.
  static const String edgeFunctionName = 'scan-receipt';
}
