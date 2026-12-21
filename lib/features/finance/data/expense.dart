
import 'package:housekeeping_management_system/features/finance/data/expense_columns.dart';
import 'package:housekeeping_management_system/features/finance/data/expense_type.dart';

// Represents one expense record from Supabase.
class Expense {
  const Expense({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    this.receiptNumber,
    this.entryMethod,
    this.receiptImagePath,
    this.description, // Add description.
  });

  final int id;
  final ExpenseType type;
  final double amount;
  final DateTime date;
  final String? receiptNumber;
  final EntryMethod? entryMethod;
  final String? receiptImagePath;

  // Custom description for Others.
  final String? description;


// Convert a Supabase database row into an Expense object.
  factory Expense.fromMap(Map<String, dynamic> m) {
    // Read and validate the expense category.
    final typeValue = m[ExpenseColumns.type] as String?;
    final expenseType = ExpenseType.fromDb(typeValue);

    if (expenseType == null) {
      throw FormatException(
        'Unknown expense type from database: $typeValue',
      );
    }

    return Expense(
      // Read basic expense information.
      id: (m[ExpenseColumns.id] as num).toInt(),
      type: expenseType,
      amount: (m[ExpenseColumns.amount] as num).toDouble(),
      date: DateTime.parse(m[ExpenseColumns.date] as String),

      // Read the entry method.
      entryMethod: EntryMethod.fromDb(
        m[ExpenseColumns.entryMethod] as String?,
      ),

      // Read optional receipt information.
      receiptNumber: m[ExpenseColumns.receiptNum] as String?,
      receiptImagePath: m[ExpenseColumns.receiptImage] as String?,

      // Read custom expense description.
      description: m[ExpenseColumns.description] as String?,
    );
  }
}

