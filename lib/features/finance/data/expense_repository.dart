import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/finance/data/expense.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_columns.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/services/image_compression_service.dart';

/// Talks to Supabase: Business_Expenses table + private receipts bucket.
class ExpenseRepository {
  ExpenseRepository(this._client);

  final SupabaseClient _client;

  // Supabase table and Storage bucket names.
  static const _table = ExpenseColumns.table;
  static const _bucket = 'receipts';

  // Convert DateTime into the YYYY-MM-DD format required by Supabase.
  String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------
  // Fetch expenses for a given month, newest first.
  // ---------------------------------------------------------------
  Future<List<Expense>> fetchByMonth(int year, int month) async {
    final start = DateTime(year, month, 1);
    final next = DateTime(year, month + 1, 1);

    // Retrieve expense records from Supabase.
    final rows = await _client
        .from(_table)
        .select()
        .gte(ExpenseColumns.date, _day(start))
        .lt(ExpenseColumns.date, _day(next))
        .order(ExpenseColumns.date, ascending: false)
        .order(ExpenseColumns.createdAt, ascending: false);

    // Convert database rows into Expense objects.
    return rows.map<Expense>((r) => Expense.fromMap(r)).toList();
  }

  // ---------------------------------------------------------------
  // Add a new expense and upload its receipt if provided.
  // If database insertion fails, remove the uploaded image.
  // ---------------------------------------------------------------

  Future<void> add({
    required ExpenseType type,
    required double amount,
    required DateTime date,
    required EntryMethod method,
    String? receiptNumber,
    String? description,
    File? receipt,
  }) async {
    // Check the current Supabase login session.
    final user = _client.auth.currentUser;
    debugPrint('Current Supabase User: ${user?.id}');

    // Store the uploaded image path.
    String? path;
    bool imageUploaded = false;

    // Track the current saving step for debugging.
    String currentStep = 'Starting save process';

    try {
      // STEP 1: Compress and upload receipt image if selected.
      if (receipt != null) {
        currentStep = 'Compressing receipt image';

        // Compress the original receipt into JPEG format.
        final compressedReceipt = await ImageCompressionService.compressReceipt(
          receipt,
        );

        // Print original and compressed image sizes.
        debugPrint('Original size: ${receipt.lengthSync()} bytes');
        debugPrint('Compressed size: ${compressedReceipt.lengthSync()} bytes');

        // Generate a unique storage path.
        final uid = user?.id ?? 'anonymous';
        path = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';

        // Upload the compressed image to Supabase Storage.
        currentStep = 'Uploading compressed receipt image';

        await _client.storage
            .from(_bucket)
            .upload(
              path,
              compressedReceipt,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                upsert: false,
              ),
            );

        // Mark the upload as successful.
        imageUploaded = true;
        debugPrint('Receipt uploaded successfully: $path');
      } else {
        // Continue saving without a receipt image.
        debugPrint('No receipt selected');
      }

      // STEP 2: Insert expense information into Supabase Database.
      currentStep = 'Inserting expense into database';

      await _client.from(_table).insert({
        // Save basic expense information.
        ExpenseColumns.entryMethod: method.dbValue,
        ExpenseColumns.date: _day(date),
        ExpenseColumns.type: type.dbValue,
        ExpenseColumns.amount: amount,

        // Save receipt number if provided.
        ExpenseColumns.receiptNum:
            (receiptNumber == null || receiptNumber.trim().isEmpty)
            ? null
            : receiptNumber.trim(),

        // Save custom expense description.
        ExpenseColumns.description:
            (description == null || description.trim().isEmpty)
            ? null
            : description.trim(),

        // Save uploaded receipt image path.
        ExpenseColumns.receiptImage: path,
      });

      // Confirm successful database insertion.
      debugPrint('STEP 3: Database insert successful');
      debugPrint('Expense saved successfully!');
    } catch (e, stackTrace) {
      // Display the exact step and error.
      debugPrint('SAVE EXPENSE FAILED AT: $currentStep');
      debugPrint('SAVE EXPENSE ERROR: $e');
      debugPrint('STACK TRACE: $stackTrace');

      // Remove the uploaded image if database insertion failed.
      if (imageUploaded && path != null) {
        try {
          await _client.storage.from(_bucket).remove([path]);
        } catch (cleanupError) {
          debugPrint('IMAGE CLEANUP ERROR: $cleanupError');
        }
      }

      // Return the original error to the calling page.
      rethrow;
    }
  }

  // ---------------------------------------------------------------
  // Update an existing expense record in Supabase.
  // ---------------------------------------------------------------
  Future<void> update({
    required int id,
    required ExpenseType type,
    required double amount,
    required DateTime date,
    required EntryMethod method,
    String? receiptNumber,
    String? description,
    String? receiptImagePath,
  }) async {
    // Update the existing expense record.
    await _client
        .from(_table)
        .update({
          // Update basic expense information.
          ExpenseColumns.entryMethod: method.dbValue,
          ExpenseColumns.date: _day(date),
          ExpenseColumns.type: type.dbValue,
          ExpenseColumns.amount: amount,

          // Update receipt number.
          ExpenseColumns.receiptNum:
              (receiptNumber == null || receiptNumber.trim().isEmpty)
              ? null
              : receiptNumber.trim(),

          // Save or clear the custom expense description.
          ExpenseColumns.description:
              (description == null || description.trim().isEmpty)
              ? null
              : description.trim(),

          // Keep the existing receipt image path.
          ExpenseColumns.receiptImage: receiptImagePath,
        })
        .eq(ExpenseColumns.id, id);
  }

  // ---------------------------------------------------------------
  // Delete an expense record and its associated receipt image.
  // ---------------------------------------------------------------
  Future<void> delete(int id) async {
    // Find the existing expense before deleting it.
    final row = await _client
        .from(_table)
        .select(ExpenseColumns.receiptImage)
        .eq(ExpenseColumns.id, id)
        .maybeSingle();

    // Get the stored receipt image path.
    final receiptPath = row?[ExpenseColumns.receiptImage] as String?;

    // Delete the expense record from the database.
    await _client.from(_table).delete().eq(ExpenseColumns.id, id);

    // Remove the receipt image from Supabase Storage if it exists.
    if (receiptPath != null && receiptPath.isNotEmpty) {
      try {
        await _client.storage.from(_bucket).remove([receiptPath]);
      } catch (e) {
        // The database record is already deleted.
        debugPrint('Receipt image deletion failed: $e');
      }
    }
  }

  // ---------------------------------------------------------------
  // Generate a temporary signed URL (valid for one hour).
  // Used to display a stored receipt image.
  // ---------------------------------------------------------------
  Future<String> receiptUrl(String path) =>
      _client.storage.from(_bucket).createSignedUrl(path, 3600);
}
