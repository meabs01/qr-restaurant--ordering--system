import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// One row in the [PasswordStrengthChecklist].
class PasswordCheck {
  const PasswordCheck(this.label, this.met);
  final String label;
  final bool met;
}

/// Live checklist of password requirements. Each row flips from muted to
/// brand-green with a check icon the moment its rule is satisfied. Used in
/// the register, change-password, and forgot-password screens so they share
/// the same visual + behavioural contract.
class PasswordStrengthChecklist extends StatelessWidget {
  const PasswordStrengthChecklist({
    super.key,
    required this.checks,
    this.allMet,
  });

  final List<PasswordCheck> checks;

  /// Optional override for the overall-met colour tint. Defaults to
  /// computing from [checks].
  final bool? allMet;

  @override
  Widget build(BuildContext context) {
    final met = allMet ?? checks.every((c) => c.met);
    final tint = met ? Colors.green : AppColors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tint.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in checks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(
                    c.met
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 16,
                    color: c.met ? Colors.green : AppColors.textLight,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    c.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.met ? Colors.green : AppColors.textLight,
                      decoration: c.met
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Evaluates the Melodian standard password rules against [password].
/// Used by register, change-password and forgot-password screens.
List<PasswordCheck> standardPasswordChecks(String password) {
  return [
    PasswordCheck('8+ characters', password.length >= 8),
    PasswordCheck('Uppercase letter', RegExp(r'[A-Z]').hasMatch(password)),
    PasswordCheck('Lowercase letter', RegExp(r'[a-z]').hasMatch(password)),
    PasswordCheck('Number', RegExp(r'[0-9]').hasMatch(password)),
  ];
}

bool isStrongPassword(String password) =>
    standardPasswordChecks(password).every((c) => c.met);