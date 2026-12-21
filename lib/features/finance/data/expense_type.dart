
import 'package:material_ui/material_ui.dart';

// The 8 expense categories used by the Housekeeping Management System.
enum ExpenseType {
  petrol(
    'Petrol',
    'Petrol',
    Icons.local_gas_station_rounded,
  ),

  transportation(
    'Transportation',
    'Transportation',
    Icons.directions_bus_rounded,
  ),

  rental(
    'Rental',
    'Rental',
    Icons.home_work_rounded,
  ),

  utilities(
    'Utilities',
    'Utilities',
    Icons.electrical_services_rounded,
  ),

  staffWelfare(
    'Staff Welfare',
    'Welfare',
    Icons.groups_rounded,
  ),

  maintenanceRepair(
    'Maintenance & Repair',
    'Maintenance',
    Icons.build_rounded,
  ),

  officeExpenses(
    'Office Expenses',
    'Office Expenses',
    Icons.business_center_rounded,
  ),

  others(
    'Others',
    'Others',
    Icons.category_rounded,
  );

  // Constructor for database value, UI label and icon.
  const ExpenseType(this.dbValue, this.label, this.icon);

  // Exact value saved to Supabase.
  final String dbValue;

  // Category name displayed in the UI.
  final String label;

  // Icon displayed in the category button.
  final IconData icon;

  // Convert Supabase Enum value into ExpenseType.
  static ExpenseType? fromDb(String? value) {
    if (value == null) return null;

    for (final type in ExpenseType.values) {
      if (type.dbValue.toLowerCase() == value.toLowerCase()) {
        return type;
      }
    }

    return null;
  }
}

// Identifies whether the expense was entered manually or through AI scanning.
enum EntryMethod {
  manual('manual'),
  aiScan('ai_scan');

  const EntryMethod(this.dbValue);

  final String dbValue;

  // Convert database value into EntryMethod.
  static EntryMethod fromDb(String? value) {
    return EntryMethod.values.firstWhere(
          (method) => method.dbValue == value,
      orElse: () => EntryMethod.manual,
    );
  }
}
