import 'package:material_ui/material_ui.dart';

/// Single source of truth for the app's colours.
///
/// Change a colour here and the whole app follows.
class AppColors {
  AppColors._();

  // ------------------ DARK BLUE (the app's main colour) ------------------

  /// Main dark navy: buttons, icons, selected states, progress, etc.
  static const Color primaryIndigo = Color(0xFF0D164F);

  /// Kept for older code that refers to "darkIndigo" (same navy).
  static const Color darkIndigo = primaryIndigo;

  /// App bar colour. Identical to the Home page app bar so every page's
  /// top bar matches Home.
  static const Color appBar = Color(0xFF03152F);

  /// Very pale tint. Only for soft backgrounds (never for buttons/icons).
  static const Color lightIndigo = Color(0xFFE8EAF6);

  // ------------------ ACCENTS & NEUTRALS ------------------

  static const Color secondaryYellow = Color(0xFFFBC02D);
  static const Color lightYellow = Color(0xFFFFF8E1);

  static const Color background = Color(0xFFF5F6FC);
  static const Color darkText = Color(0xFF263238);
  static const Color greyText = Color(0xFF757B91);
}

/// The app-wide Material theme.
///
/// Every button type, the app bar, icons, chips, pickers and snack bars
/// take their colour from here, so screens no longer need to style them
/// one by one.
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    const navy = AppColors.primaryIndigo;

    // Material 3 normally generates pale blue "container" tints from the
    // seed colour (selected chips, segmented buttons, time picker, tonal
    // buttons, dialogs, cards...). They are all forced to navy / white here
    // so no light blue can leak in.
    final scheme =
        ColorScheme.fromSeed(
          seedColor: navy,
          brightness: Brightness.light,
        ).copyWith(
          primary: navy,
          onPrimary: Colors.white,
          primaryContainer: navy,
          onPrimaryContainer: Colors.white,
          secondary: AppColors.secondaryYellow,
          onSecondary: navy,
          secondaryContainer: navy,
          onSecondaryContainer: Colors.white,
          tertiaryContainer: navy,
          onTertiaryContainer: Colors.white,
          inversePrimary: AppColors.secondaryYellow,
          surfaceTint: Colors.transparent,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: Colors.white,
          surfaceContainerHigh: Colors.white,
        );

    final navyDisabled = navy.withValues(alpha: 0.38);

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: scheme,

      // ------------------ APP BAR ------------------
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.appBar,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
        actionsIconTheme: IconThemeData(color: Colors.white),
      ),

      // ------------------ ICONS ------------------
      iconTheme: const IconThemeData(color: navy),
      listTileTheme: const ListTileThemeData(iconColor: navy),

      // ------------------ BUTTONS ------------------
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: navyDisabled,
          disabledForegroundColor: Colors.white70,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          disabledBackgroundColor: navyDisabled,
          disabledForegroundColor: Colors.white70,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: navy,
          disabledForegroundColor: navyDisabled,
          side: const BorderSide(color: navy),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: navy,
          disabledForegroundColor: navyDisabled,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: navy,
          selectedBackgroundColor: navy,
          selectedForegroundColor: Colors.white,
        ),
      ),

      // Floating action buttons keep the app's yellow accent with a navy icon
      // (same as the existing "+" buttons).
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.secondaryYellow,
        foregroundColor: navy,
      ),

      // ------------------ SNACK BARS ------------------
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: navy,
        actionTextColor: AppColors.secondaryYellow,
      ),
    );
  }
}
