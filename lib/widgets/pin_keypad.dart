import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// Tap-only number pad used by the App Lock screen and PIN setup sheet.
/// Backspace clears the last digit (or holds to clear all when empty).
/// If [showBiometric] is true, the bottom-left key renders a fingerprint
/// icon that fires [onBiometric].
class PinKeypad extends StatelessWidget {
  const PinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
    this.showBiometric = false,
  });

  final void Function(int digit) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final bool showBiometric;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final maxW = c.maxWidth.clamp(0.0, 320.0);
        final keySize = (maxW - 32) / 3;
        return SizedBox(
          width: maxW,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _row(['1', '2', '3'], keySize),
              const SizedBox(height: 12),
              _row(['4', '5', '6'], keySize),
              const SizedBox(height: 12),
              _row(['7', '8', '9'], keySize),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _bottomLeft(keySize),
                  SizedBox(width: keySize, height: keySize),
                  _backspaceKey(keySize),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(List<String> digits, double keySize) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final d in digits) ...[
          _digitKey(d, keySize),
          if (d != digits.last) const SizedBox(width: 12),
        ],
      ],
    );
  }

  Widget _digitKey(String d, double size) {
    return _PinKey(
      size: size,
      onTap: () => onDigit(int.parse(d)),
      child: Text(
        d,
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _backspaceKey(double size) {
    return _PinKey(
      size: size,
      onTap: onBackspace,
      child: const Icon(
        Icons.backspace_outlined,
        size: 24,
        color: AppColors.textDark,
      ),
    );
  }

  Widget _bottomLeft(double size) {
    if (showBiometric && onBiometric != null) {
      return _PinKey(
        size: size,
        onTap: onBiometric!,
        child: const Icon(
          Icons.fingerprint,
          size: 28,
          color: AppColors.primary,
        ),
      );
    }
    return SizedBox(width: size, height: size);
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({required this.size, required this.onTap, required this.child});
  final double size;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(child: child),
        ),
      ),
    );
  }
}