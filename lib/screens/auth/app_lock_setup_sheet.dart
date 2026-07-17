import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../services/app_lock_service.dart';
import '../../widgets/melodian_toast.dart';
import '../../widgets/pin_keypad.dart';

/// Two-step flow for setting or changing the PIN: enter, confirm, save.
/// Shown as a modal bottom sheet from the Account page.
class AppLockSetupSheet extends StatefulWidget {
  const AppLockSetupSheet({super.key});

  static Future<void> show(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ChangeNotifierProvider<AppLockService>.value(
        value: context.read<AppLockService>(),
        child: const AppLockSetupSheet(),
      ),
    );
  }

  @override
  State<AppLockSetupSheet> createState() => _AppLockSetupSheetState();
}

class _AppLockSetupSheetState extends State<AppLockSetupSheet> {
  String _step1 = '';
  String _step2 = '';
  bool _confirmStep = false;
  bool _busy = false;

  void _onDigit(int d) {
    if (_busy) return;
    if (!_confirmStep) {
      if (_step1.length >= AppLockService.pinLength) return;
      setState(() => _step1 += d.toString());
      if (_step1.length == AppLockService.pinLength) {
        setState(() => _confirmStep = true);
      }
    } else {
      if (_step2.length >= AppLockService.pinLength) return;
      setState(() => _step2 += d.toString());
      if (_step2.length == AppLockService.pinLength) {
        _submit();
      }
    }
  }

  void _onBackspace() {
    if (_busy) return;
    if (!_confirmStep) {
      if (_step1.isEmpty) return;
      setState(() => _step1 = _step1.substring(0, _step1.length - 1));
    } else {
      if (_step2.isEmpty) {
        setState(() {
          _confirmStep = false;
        });
        return;
      }
      setState(() => _step2 = _step2.substring(0, _step2.length - 1));
    }
  }

  Future<void> _submit() async {
    if (_step1 != _step2) {
      showMelodianToast(context, 'PINs do not match — try again',
          type: ToastType.error);
      setState(() {
        _step1 = '';
        _step2 = '';
        _confirmStep = false;
      });
      return;
    }
    _busy = true;
    await context.read<AppLockService>().setPin(_step1);
    _busy = false;
    if (!mounted) return;
    Navigator.of(context).pop();
    showMelodianToast(context, 'PIN updated', type: ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    final entered = _confirmStep ? _step2 : _step1;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Icon(Icons.lock_outline, size: 40, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(
              _confirmStep ? 'Confirm your PIN' : 'Set a new PIN',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${AppLockService.pinLength} digits — keep it memorable but secret.',
              style: const TextStyle(color: AppColors.textLight),
            ),
            const SizedBox(height: 24),
            _PinDots(
              total: AppLockService.pinLength,
              filled: entered.length,
            ),
            const SizedBox(height: 24),
            PinKeypad(onDigit: _onDigit, onBackspace: _onBackspace),
          ],
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  const _PinDots({required this.total, required this.filled});
  final int total;
  final int filled;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < total; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? AppColors.primary : Colors.transparent,
              border: Border.all(color: AppColors.primary, width: 1.5),
            ),
          ),
      ],
    );
  }
}