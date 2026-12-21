import 'dart:io';

import 'package:housekeeping_management_system/core/themes/app_theme.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/core/providers/navigation_provider.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';
import 'package:housekeeping_management_system/features/finance/providers/expense_providers.dart';
import 'package:housekeeping_management_system/features/receipt_scanning/presentation/receipt_camera_view.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/add_expense_page.dart';
import 'package:housekeeping_management_system/features/finance/presentation/screens/expense_records_page.dart';

/// UI-11 / UI-12: Business Expenses.
///   [Auto Scan]    -> live camera (gallery / shutter / flash)
///   [Manual Entry] -> the expense form
/// The list icon (top right) opens the saved expense records.
class ExpensesPage extends ConsumerStatefulWidget {
  const ExpensesPage({super.key});

  @override
  ConsumerState<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends ConsumerState<ExpensesPage> {
  static const Color _indigo = AppColors.primaryIndigo;
  static const int _expensesTabIndex = 3;

  EntryMethod _mode = EntryMethod.aiScan;
  bool _cameraPaused = false; // true while the review form is on top
  int _manualFormKey = 0; // bump to reset the manual form after saving

  Future<void> _onCaptured(File file) async {
    setState(() => _cameraPaused = true);
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddExpensePage(method: EntryMethod.aiScan, initialReceipt: file),
      ),
    );
    if (!mounted) return;
    setState(() => _cameraPaused = false);
    if (saved == true) _afterSaved();
  }

  void _afterSaved() {
    ref.invalidate(expensesProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Expense saved'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _indigo,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _openRecords() {
    setState(() => _cameraPaused = true);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpenseRecordsPage()),
    ).then((_) {
      if (mounted) setState(() => _cameraPaused = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // The tabs live in an IndexedStack, so only run the camera while the
    // Expenses tab is actually visible.
    final onThisTab = ref.watch(navigationProvider) == _expensesTabIndex;
    final isScan = _mode == EntryMethod.aiScan;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Business Expenses',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Expense records',
            onPressed: _openRecords,
            icon: const Icon(Icons.receipt_long_outlined),
          ),
        ],
      ),
      body: isScan ? _scanBody(onThisTab) : _manualBody(),
    );
  }

  Widget _scanBody(bool onThisTab) {
    final cameraOn = onThisTab && !_cameraPaused;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Stack(
        children: [
          Positioned.fill(
            child: cameraOn
                ? ReceiptCameraView(onCaptured: _onCaptured)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: const Color(0xFF2E3B2A),
                      child: const Center(
                        child: Icon(
                          Icons.photo_camera_outlined,
                          color: Colors.white38,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
          ),
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: _ModeChips(
              mode: _mode,
              onDark: true,
              onChanged: (m) => setState(() => _mode = m),
            ),
          ),
        ],
      ),
    );
  }

  Widget _manualBody() {
    return Column(
      children: [
        // Keep the mode buttons at the same position as Auto Scan.
        Padding(
          // Match the button's vertical position in Auto Scan mode.
          padding: const EdgeInsets.only(top: 24),
          child: _ModeChips(
            mode: _mode,
            onDark: false,
            onChanged: (m) => setState(() => _mode = m),
          ),
        ),
        Expanded(
          child: AddExpensePage(
            key: ValueKey(_manualFormKey),
            method: EntryMethod.manual,
            embedded: true,
            onSaved: () {
              setState(() => _manualFormKey++);
              _afterSaved();
            },
          ),
        ),
      ],
    );
  }
}

class _ModeChips extends StatelessWidget {
  const _ModeChips({
    required this.mode,
    required this.onDark,
    required this.onChanged,
  });

  final EntryMethod mode;
  final bool onDark;
  final ValueChanged<EntryMethod> onChanged;

  Widget _chip(String label, EntryMethod value) {
    final selected = mode == value;
    final bg = selected
        ? AppColors.primaryIndigo
        : (onDark ? Colors.black45 : const Color(0xFFE8EAF6));
    final fg = selected
        ? Colors.white
        : (onDark ? Colors.white : AppColors.primaryIndigo);
    return GestureDetector(
      onTap: () => onChanged(value),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: fg,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep both buttons centered with consistent spacing.
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _chip('Auto Scan', EntryMethod.aiScan),
        const SizedBox(width: 8),
        _chip('Manual Entry', EntryMethod.manual),
      ],
    );
  }
}
