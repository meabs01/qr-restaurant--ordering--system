import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../services/app_lock_service.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/melodian_toast.dart';
import '../../widgets/pin_keypad.dart';

/// Full-screen app lock. Reached when [AppLockService.evaluateOnResume]
/// decides the configured timeout has elapsed. Asks for the 4-digit PIN
/// (or, if enabled + available, fingerprint). 5 wrong PINs force-logout.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _entered = '';
  int _failedAttempts = 0;
  bool _busy = false;

  void _onDigit(int d) {
    if (_busy) return;
    if (_entered.length >= AppLockService.pinLength) return;
    setState(() => _entered += d.toString());
    if (_entered.length == AppLockService.pinLength) {
      _verify();
    }
  }

  void _onBackspace() {
    if (_busy) return;
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  Future<void> _verify() async {
    final service = context.read<AppLockService>();
    _busy = true;
    final ok = service.verifyPin(_entered);
    _busy = false;
    if (ok) {
      _failedAttempts = 0;
      service.unlock();
      return;
    }
    _failedAttempts += 1;
    if (_failedAttempts >= AppLockService.maxFailedAttempts) {
      _forceLogout();
      return;
    }
    setState(() => _entered = '');
    showMelodianToast(
      context,
      'Incorrect PIN (${AppLockService.maxFailedAttempts - _failedAttempts} attempts left)',
      type: ToastType.error,
    );
  }

  Future<void> _forceLogout() async {
    final service = context.read<AppLockService>();
    final auth = context.read<AuthProvider>();
    await service.wipeSettings();
    await auth.logout();
  }

  Future<void> _useBiometric() async {
    final service = context.read<AppLockService>();
    _busy = true;
    final ok = await service.authenticateWithBiometrics();
    _busy = false;
    if (!mounted) return;
    if (ok) {
      service.unlock();
    } else {
      showMelodianToast(context, 'Biometric failed — use your PIN',
          type: ToastType.warning);
    }
  }

  @override
  void initState() {
    super.initState();
    // If the user has biometric enabled and the device is capable, prompt
    // immediately on entry so fingerprint unlocks without a tap.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final service = context.read<AppLockService>();
      if (service.biometricEnabled && service.biometricsAvailable) {
        _useBiometric();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<AppLockService>();
    final showBio = service.biometricEnabled && service.biometricsAvailable;
    return PopScope(
      canPop: false, // back gesture can't bypass the lock
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
                    child: Column(
                      children: [
                        const BrandLogo(
                          fontSize: 28,
                          textColor: Colors.white,
                          mOutline: Colors.white,
                        ),
                        const SizedBox(height: 36),
                        const Icon(
                          Icons.lock_rounded,
                          size: 48,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Enter your PIN to unlock',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _PinDots(
                          total: AppLockService.pinLength,
                          filled: _entered.length,
                        ),
                        const SizedBox(height: 32),
                        PinKeypad(
                          onDigit: _onDigit,
                          onBackspace: _onBackspace,
                          onBiometric: showBio ? _useBiometric : null,
                          showBiometric: showBio,
                        ),
                        const SizedBox(height: 12),
                        if (_failedAttempts > 0)
                          Text(
                            'Failed attempts: $_failedAttempts / ${AppLockService.maxFailedAttempts}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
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
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? Colors.white : Colors.white.withValues(alpha: 0.25),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
          ),
      ],
    );
  }
}