// ─────────────────────────────────────────────────────────────
//  status_badge.dart — Student 4
//  A reusable widget that displays the current status of a
//  produce batch as a colour-coded badge.
//  Used on every screen that shows batch status.
//
//  Pending  → Amber
//  Verified → Blue
//  Paid     → Green
//  Disputed → Red
// ─────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  // ── Get colour based on status ─────────────────────────────
  Color _getColor() {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFF59E0B); // Amber
      case 'verified':
        return const Color(0xFF2563EB); // Blue
      case 'paid':
        return const Color(0xFF16A34A); // Green
      case 'disputed':
        return const Color(0xFFDC2626); // Red
      default:
        return const Color(0xFF6B7280); // Grey
    }
  }

  // ── Get icon based on status ───────────────────────────────
  IconData _getIcon() {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.hourglass_empty_rounded;
      case 'verified':
        return Icons.verified_rounded;
      case 'paid':
        return Icons.payments_rounded;
      case 'disputed':
        return Icons.warning_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_getIcon(), color: color, size: 16),
          const SizedBox(width: 6),
          Text(
            status,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
