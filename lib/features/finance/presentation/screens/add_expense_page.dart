import 'dart:io';

import 'package:housekeeping_management_system/core/themes/app_theme.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/features/finance/data/expense.dart';
import 'package:housekeeping_management_system/core/constants/ai_config.dart';
import 'package:housekeeping_management_system/services/receipt_extraction.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';
import 'package:housekeeping_management_system/features/receipt_scanning/providers/receipt_scan_providers.dart';
import 'package:shared_preferences/shared_preferences.dart'; //dont ask again prompt option - ai consent after input image

/// UI-11 (manual) and UI-12 (AI receipt scan) share this one form.
/// - manual: admin types everything, receipt is optional evidence.
/// - aiScan: admin captures/uploads a receipt, the form is auto-filled,
///           admin reviews/edits, then confirms (FR-13, FR-AI-01).
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({
    super.key,
    required this.method,
    this.initialReceipt,
    this.expense, // Existing expense for Edit Mode.
    this.embedded = false,
    this.onSaved,
  });

  final EntryMethod method;

  /// A receipt already captured by the camera screen -> scanned immediately.
  final File? initialReceipt;

  /// true = shown inside the Expenses tab (no AppBar, resets after saving).
  final bool embedded;
  final VoidCallback? onSaved;
  // Existing expense for Edit Mode.
  final Expense? expense;

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  static const Color _indigo = AppColors.primaryIndigo;
  static const Color _yellow = Color(0xFFFBC02D);
  static const Color _grey = Color(0xFF757B91);

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _receiptNoCtrl = TextEditingController();
  final _picker = ImagePicker();

  // Controller for custom expense description.
  final _descriptionCtrl = TextEditingController();

  ExpenseType? _type;
  // Default the expense date to today.
  // Use today's local date without retaining the current time.
  DateTime? _date = DateUtils.dateOnly(DateTime.now());
  File? _receipt;

  String? _ocrText; // cached so "Retry" does not redo OCR
  bool _scanning = false;
  bool _saving = false;
  bool _typeError = false;
  bool _dateError = false;
  String? _scanMessage; // info / error banner text
  bool _scanFailed = false; // true -> show Retry button
  bool _filledByAi = false;

  // AI scanning should only start when adding a new expense.
  // Editing an existing AI-scanned expense should not scan again.
  bool get _isAi =>
      widget.expense == null && widget.method == EntryMethod.aiScan;

  @override
  void initState() {
    super.initState();

    // Check whether the page is editing an existing expense.
    final existingExpense = widget.expense;

    if (existingExpense != null) {
      // EDIT MODE: Fill the form with existing expense information.
      _type = existingExpense.type;
      _date = existingExpense.date;
      _amountCtrl.text = existingExpense.amount.toStringAsFixed(2);
      _receiptNoCtrl.text = existingExpense.receiptNumber ?? '';
      _descriptionCtrl.text = existingExpense.description ?? '';

      // Keep the original entry method when editing.
      _filledByAi = existingExpense.entryMethod == EntryMethod.aiScan;
    } else if (_isAi) {
      // ADD MODE: AI flow starts by taking a photo or choosing a receipt.
      final first = widget.initialReceipt;

      if (first != null) {
        _receipt = first;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _runScan();
        });
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _chooseSource();
        });
      }
    }
  }

  @override
  void dispose() {
    // Dispose all text controllers to release resources.
    _amountCtrl.dispose();
    _receiptNoCtrl.dispose();
    _descriptionCtrl.dispose();

    super.dispose();
  }

  // ------------------------------------------------------------------
  // Receipt picking (camera / gallery)
  // ------------------------------------------------------------------

  Future<void> _chooseSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: _indigo),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _indigo),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;
    await _pick(source);
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final x = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        imageQuality: 85,
      );
      if (x == null) return;

      setState(() {
        _receipt = File(x.path);
        _ocrText = null;
        _scanMessage = null;
        _scanFailed = false;
      });

      if (_isAi) await _runScan();
    } catch (_) {
      _snack(
        'Could not open the camera/gallery. Check app permissions.',
        error: true,
      );
    }
  }

  void _removeReceipt() => setState(() {
    _receipt = null;
    _ocrText = null;
    _scanMessage = null;
    _scanFailed = false;
  });

  // ------------------------------------------------------------------
  // AI scan: OCR -> AI -> fill the form  (FR-AI-01 steps 3-6)
  // ------------------------------------------------------------------

  Future<void> _runScan() async {
    final file = _receipt;
    if (file == null) return;

    // NFR-AI-04: only send text to an external AI after consent.
    if (AiConfig.useSupabaseEdgeFunction && _ocrText == null) {
      final ok = await _askConsent();
      if (ok != true) return;
    }

    setState(() {
      _scanning = true;
      _scanMessage = null;
      _scanFailed = false;
    });

    try {
      // 3) on-device OCR (skipped on retry – text is cached)
      _ocrText ??= await ref.read(receiptOcrServiceProvider).readText(file);

      // 4-5) AI / parser
      final result = await ref
          .read(receiptAiServiceProvider)
          .extract(_ocrText!);

      if (!mounted) return;
      _applyExtraction(result);
    } on UnreadableReceiptException {
      if (!mounted) return;
      setState(() {
        _scanMessage = 'This receipt could not be processed. Try a clearer, well-lit photo, or enter the details manually.';
        _scanFailed = true;
      });
    } on ReceiptAiUnavailableException {
      if (!mounted) return;
      setState(() {
        _scanMessage = 'The AI service is unavailable right now. You can retry, or enter the expense manually.';
        _scanFailed = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scanMessage = 'Something went wrong while scanning. Please retry.';
        _scanFailed = true;
      });
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _applyExtraction(ReceiptExtraction r) {
    setState(() {
      if (r.type != null) _type = r.type;
      if (r.date != null) _date = r.date;
      if (r.amount != null) _amountCtrl.text = r.amount!.toStringAsFixed(2);
      if (r.receiptNumber != null && _receiptNoCtrl.text.isEmpty) {
        _receiptNoCtrl.text = r.receiptNumber!;
      }
      _filledByAi = true;
      _typeError = false;
      _dateError = false;

      final basic = r.source == 'local'
          ? ' (basic scan – AI not connected yet)'
          : '';
      _scanMessage = r.isComplete
          ? 'Receipt scanned$basic. Please check the details below before saving.'
          : 'Could not identify the ${r.missingFields.join(', ')}$basic. Please fill in the missing details.';
      _scanFailed = false;
    });
  }

  // Show the AI consent dialog and remember the user's choice when requested.
  Future<bool> _askConsent() async {
    final prefs = await SharedPreferences.getInstance();

    // Check whether the user has previously chosen to remember their decision.
    final savedConsent = prefs.getBool('receipt_ai_consent');

    if (savedConsent != null) {
      return savedConsent;
    }

    if (!mounted) {
      return false;
    }

    bool dontAskAgain = false;

    // Show the consent dialog for the first-time user.
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Send receipt text to AI?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The text read from this receipt will be sent securely '
                'to an AI service to find the amount, date and expense type. '
                'The image itself is not sent.',
              ),

              // Allow users to remember their consent decision.
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("Don't ask again"),
                value: dontAskAgain,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (value) {
                  setDialogState(() {
                    dontAskAgain = value ?? false;
                  });
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );

    final consent = result ?? false;

    // Save the decision only when the user checks Don't ask again.
    if (dontAskAgain && result != null) {
      await prefs.setBool('receipt_ai_consent', consent);
    }

    return consent;
  }

  // ------------------------------------------------------------------
  // Save (FR-13 steps 4-5)
  // ------------------------------------------------------------------

  Future<void> _pickDate() async {
    // Set the earliest date allowed.
    final first = DateTime(2020);

    // Restrict the latest selectable date to today.
    final today = DateUtils.dateOnly(DateTime.now());

    // Use the existing date, or today if no date is selected.
    var initial = DateUtils.dateOnly(_date ?? today);

    // Ensure the initial date stays within the allowed range.
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(today)) initial = today;

    // Open the date picker without allowing future dates.
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
    );

    // Update the selected expense date.
    if (picked != null) {
      setState(() {
        _date = picked;
        _dateError = false;
      });
    }
  }

  double? get _amount =>
      double.tryParse(_amountCtrl.text.trim().replaceAll(',', ''));

  Future<void> _submit() async {
    final formOk = _formKey.currentState!.validate();
    setState(() {
      _typeError = _type == null;
      _dateError = _date == null;
    });
    if (!formOk || _type == null || _date == null) {
      _snack('Please complete all required fields.', error: true);
      return;
    }

    // Show the confirmation dialog before saving the expense.
    final confirmed = await showDialog<bool>(
      context: context,

      // Use the dialog's own context to close the correct route.
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm expense'),

        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Display the selected expense type.
            Text('Type: ${_type!.label}'),

            // Display description only when Others is selected.
            if (_type == ExpenseType.others)
              Text('Description: ${_descriptionCtrl.text.trim()}'),

            // Display expense date and amount.
            Text('Date: ${DateFormat('d MMM yyyy').format(_date!)}'),
            Text('Amount: RM ${_amount!.toStringAsFixed(2)}'),

            // Indicate whether a receipt is attached.
            if (_receipt != null) const Text('Receipt image: attached'),
          ],
        ),

        actions: [
          // Close the confirmation dialog and return false.
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Edit'),
          ),

          // Close the confirmation dialog and return true.
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    // Stop if the user cancels the confirmation dialog.
    if (confirmed != true) return;

    setState(() => _saving = true);

    try {
      // Get the repository to perform database operations.
      final repository = ref.read(expenseRepositoryProvider);

      // Check whether the form is editing an existing expense.
      if (widget.expense != null) {
        // EDIT MODE: Update the existing database record.
        await repository.update(
          id: widget.expense!.id,
          type: _type!,
          amount: _amount!,
          date: _date!,

          // Preserve the original entry method.
          method: widget.expense!.entryMethod ?? EntryMethod.manual,

          receiptNumber: _receiptNoCtrl.text,
          // Save description only when the expense type is Others.
          description: _type == ExpenseType.others
              ? _descriptionCtrl.text.trim()
              : null,
          // Keep the original receipt image path.
          receiptImagePath: widget.expense!.receiptImagePath,
        );
      } else {
        // ADD MODE: Insert a new expense record.
        await repository.add(
          type: _type!,
          amount: _amount!,
          date: _date!,
          method: _isAi && _filledByAi
              ? EntryMethod.aiScan
              : EntryMethod.manual,
          description: _type == ExpenseType.others
              ? _descriptionCtrl.text.trim()
              : null,
          receiptNumber: _receiptNoCtrl.text,
          receipt: _receipt,
        );
      }

      // Return after saving successfully.
      // Return after saving successfully.
      if (!mounted) return;

      if (widget.embedded) {
        // Embedded mode: refresh the parent Expenses page.
        widget.onSaved?.call();
      } else {
        // Standalone mode: only pop if a previous route exists.
        final navigator = Navigator.of(context);

        if (navigator.canPop()) {
          navigator.pop(true);
        } else {
          // No previous route exists, so avoid popping an empty navigator.
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Expense saved successfully.')),
          );
        }
      }
    } catch (e) {
      // Display an error if saving fails.
      _snack(
        'The expense could not be saved. Check your internet connection and try again.',
        error: true,
      );

      debugPrint('SAVE EXPENSE ERROR: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.red.shade700 : _indigo,
      ),
    );
  }

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final busy = _scanning || _saving;

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              // Display a different title when editing an existing expense.
              title: Text(
                widget.expense != null
                    ? 'Edit Expense'
                    : (_isAi ? 'AI Receipt Scan' : 'Manual Expense'),
              ),
              foregroundColor: Colors.white,
            ),
      body: AbsorbPointer(
        absorbing: busy,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              _receiptCard(),
              if (_scanMessage != null) _banner(),
              const SizedBox(height: 16),

              _label('Expense type *'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in ExpenseType.values)
                    ChoiceChip(
                      avatar: Icon(t.icon, size: 18),
                      label: Text(t.label),
                      selected: _type == t,

                      // Update expense type and clear description when leaving Others.
                      onSelected: (_) => setState(() {
                        _type = t;
                        _typeError = false;

                        // Clear the previous description when selecting another category.
                        if (t != ExpenseType.others) {
                          _descriptionCtrl.clear();
                        }
                      }),
                    ),
                ],
              ),

              if (_typeError) _errorText('Please select an expense type'),

              const SizedBox(height: 20),

              // Only show the custom description field for Others.
              if (_type == ExpenseType.others) ...[
                _label('Specify Expense *'),

                // Provide suggestions while allowing users to enter their own descriptions.
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: _descriptionCtrl.text),

                  // Filter the suggestions based on what the user types.
                  optionsBuilder: (TextEditingValue value) {
                    const suggestions = [
                      'Marketing & Advertising',
                      'Insurance',
                      'Licenses & Permits',
                      'Uniform & PPE',
                      'Training & Recruitment',
                      'Bank Charges',
                      'Professional Fees',
                      'Software & Subscriptions',
                      'Postage & Delivery',
                      'Miscellaneous',
                    ];

                    if (value.text.isEmpty) {
                      return suggestions;
                    }

                    return suggestions.where(
                      (item) =>
                          item.toLowerCase().contains(value.text.toLowerCase()),
                    );
                  },

                  // Save the selected suggestion.
                  onSelected: (selection) {
                    _descriptionCtrl.text = selection;
                  },

                  // Build the editable description input.
                  fieldViewBuilder:
                      (
                        context,
                        textEditingController,
                        focusNode,
                        onFieldSubmitted,
                      ) {
                        return TextFormField(
                          controller: textEditingController,
                          focusNode: focusNode,
                          textCapitalization: TextCapitalization.sentences,
                          maxLength: 100,

                          // Keep the repository controller updated.
                          onChanged: (value) {
                            _descriptionCtrl.text = value;
                          },

                          // Require a description only for Others.
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please specify the expense';
                            }
                            return null;
                          },

                          decoration: _decoration(icon: Icons.edit_note_rounded)
                              .copyWith(
                                hintText: 'Select or enter expense description',
                                counterText: '',
                              ),
                        );
                      },
                ),

                const SizedBox(height: 20),
              ],

              // Expense date field.
              _label('Date *'),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: _decoration(
                    icon: Icons.calendar_today_outlined,
                    hasError: _dateError,
                  ),
                  child: Text(
                    _date == null
                        ? 'Select date'
                        : DateFormat('d MMMM yyyy').format(_date!),
                    style: TextStyle(color: _date == null ? _grey : null),
                  ),
                ),
              ),

              if (_dateError) _errorText('Please select the date'),
              const SizedBox(height: 20),

              _label('Amount (RM) *'),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: _decoration(icon: Icons.payments_outlined)
                    .copyWith(prefixText: 'RM '),
                validator: (v) {
                  final n = double.tryParse(
                    (v ?? '').trim().replaceAll(',', ''),
                  );
                  if (n == null) return 'Please enter the amount';
                  if (n <= 0) return 'Amount must be more than 0';
                  return null;
                },
              ),
              const SizedBox(height: 20),

              _label('Receipt number (optional)'),
              TextFormField(
                controller: _receiptNoCtrl,
                decoration: _decoration(icon: Icons.tag),
              ),
              const SizedBox(height: 28),

              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _indigo,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      // Show the appropriate button label for Add or Edit Mode.
                      : Text(
                          widget.expense != null
                              ? 'SAVE CHANGES'
                              : 'SAVE EXPENSE',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- pieces ----

  Widget _receiptCard() {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isAi ? 'Receipt' : 'Receipt (optional evidence)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (_receipt == null)
              OutlinedButton.icon(
                onPressed: _chooseSource,
                icon: Icon(
                  _isAi ? Icons.document_scanner_outlined : Icons.attach_file,
                ),
                label: Text(_isAi ? 'Scan a receipt' : 'Attach receipt'),
              )
            else
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      _receipt!,
                      height: 210,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (_scanning)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 12),
                            Text(
                              'Reading receipt…',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: _scanning ? null : _removeReceipt,
                      ),
                    ),
                  ),
                ],
              ),
            if (_receipt != null && !_scanning)
              TextButton.icon(
                onPressed: _chooseSource,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Use a different receipt'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _banner() {
    final bad = _scanFailed;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bad ? const Color(0xFFFDECEA) : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                bad ? Icons.error_outline : Icons.auto_awesome,
                size: 20,
                color: bad ? Colors.red.shade700 : _indigo,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(_scanMessage!)),
            ],
          ),
          if (bad && _receipt != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _runScan,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
    ),
  );

  Widget _errorText(String text) => Padding(
    padding: const EdgeInsets.only(top: 6, left: 4),
    child: Text(
      text,
      style: TextStyle(color: Colors.red.shade700, fontSize: 12),
    ),
  );

  InputDecoration _decoration({required IconData icon, bool hasError = false}) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c),
    );
    return InputDecoration(
      prefixIcon: Icon(icon, color: _indigo),
      filled: true,
      fillColor: Colors.white,
      border: border(const Color(0xFFD0D3E2)),
      enabledBorder: border(
        hasError ? Colors.red.shade700 : const Color(0xFFD0D3E2),
      ),
      focusedBorder: border(_yellow),
    );
  }
}
