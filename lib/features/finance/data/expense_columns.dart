/// ONE place that says which Supabase table/columns the app uses.
/// If your table is named differently (case matters!), change ONLY this file.
///
/// Currently points at your existing table "Business_Expenses".
/// Column names below are the SRS names in lowercase – edit them to match
/// the real column names in your table (Supabase -> Table Editor).
class ExpenseColumns {
  // Supabase table name
  static const table = 'Business_Expenses';

  // Supabase column names
  static const id = 'Expenses_ID';
  static const entryMethod = 'Entry_Method';
  static const date = 'Expense_Date';
  static const type = 'Expense_Type';
  static const amount = 'Expense_Amount';
  static const receiptNum = 'Receipt_Num';
  static const receiptImage = 'Receipt_Image';
  // Custom description for Others category.
  static const description = 'Other_Description';
  // Timestamp column
  static const createdAt = 'created_at';
}
