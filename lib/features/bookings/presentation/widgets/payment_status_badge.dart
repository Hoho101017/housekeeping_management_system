import 'package:material_ui/material_ui.dart';

/// Obvious Paid / Unpaid marker used on the booking cards and booking tables.
///   Paid   -> green tick  (check_circle)
///   Unpaid -> red cross   (cancel)
///
/// No Tooltip is used on purpose: this widget is also drawn inside the
/// exported images, which have no Overlay.
class PaymentStatusBadge extends StatelessWidget {
  const PaymentStatusBadge({
    super.key,
    required this.status,
    this.iconOnly = false,
    this.compact = false,
  });

  /// The value of Payment_Status ("Paid" / "Unpaid").
  final String status;

  /// Only the round tick/cross (for small cards).
  final bool iconOnly;

  /// Slightly smaller label badge.
  final bool compact;

  static const Color paidColor = Color(0xFF2E7D32);
  static const Color unpaidColor = Color(0xFFC62828);

  static bool isPaid(String status) => status.trim().toLowerCase() == 'paid';

  @override
  Widget build(BuildContext context) {
    final paid = isPaid(status);
    final color = paid ? paidColor : unpaidColor;
    final icon = paid ? Icons.check_circle : Icons.cancel;

    if (iconOnly) {
      return Icon(icon, size: 18, color: color);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: color),
          const SizedBox(width: 4),
          Text(
            paid ? 'PAID' : 'UNPAID',
            style: TextStyle(
              color: color,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
