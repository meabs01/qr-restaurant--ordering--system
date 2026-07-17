import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/melodian_toast.dart';
import '../../widgets/password_strength_checklist.dart';
import '../../widgets/primary_button.dart';

/// Forgot-password flow (locked-in spec: OTP-based). Two steps:
///   1. Enter the account email → backend sends a 6-digit code (mock mode
///      returns the code so the app can finish without SMTP).
///   2. Enter the code + a new password → backend verifies and resets.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _step2 = false;
  bool _busy = false;
  bool _obscure = true;
  String? _hint;
  String _pw = '';

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _pwValid => isStrongPassword(_pw);

  Future<void> _requestCode() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      showMelodianToast(context, 'Enter a valid email.', type: ToastType.warning);
      return;
    }
    setState(() => _busy = true);
    try {
      final devCode = await context
          .read<AuthProvider>()
          .api
          .requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _step2 = true;
        _hint = devCode == null
            ? null
            : 'Dev mode code: $devCode (SMTP not configured).';
      });
      showMelodianToast(context, 'Reset code sent',
          title: 'Check your email', type: ToastType.success);
    } catch (e) {
      if (mounted) {
        showMelodianToast(context, '$e', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _emailController.text.trim();
    final code = _codeController.text.trim();
    if (code.length != 6) {
      showMelodianToast(context, 'Enter the 6-digit code.', type: ToastType.warning);
      return;
    }
    if (!_pwValid) {
      showMelodianToast(context, 'New password is too weak.',
          type: ToastType.warning);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthProvider>().api.confirmPasswordReset(
            email: email,
            code: code,
            newPassword: _passwordController.text,
          );
      if (!mounted) return;
      showMelodianToast(context, 'Password updated — sign in.',
          type: ToastType.success);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showMelodianToast(context, '$e', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 16),
            const Text(
              'Reset password',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _step2
                  ? 'Enter the 6-digit code we sent, plus your new password.'
                  : "Enter your account email and we'll send a reset code.",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _emailController,
              enabled: !_step2,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email Address'),
            ),
            if (_step2) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                    labelText: '6-digit code', counterText: ''),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'New password',
                  suffixIcon: IconButton(
                    icon: Icon(_obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                onChanged: (v) => setState(() => _pw = v),
              ),
              const SizedBox(height: 12),
              PasswordStrengthChecklist(
                checks: standardPasswordChecks(_pw),
              ),
              if (_hint != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8)),
                  child: SelectableText(_hint!,
                      style: const TextStyle(fontFamily: 'monospace')),
                ),
              ],
            ],
            const SizedBox(height: 24),
            PrimaryButton(
              text: _busy
                  ? 'Please wait…'
                  : (_step2 ? 'Reset password' : 'Send reset code'),
              onPressed: _busy
                  ? null
                  : (_step2 ? _reset : _requestCode),
            ),
            if (_step2)
              TextButton(
                onPressed: _busy ? null : _requestCode,
                child: const Text('Resend code'),
              ),
          ],
        ),
      ),
    );
  }
}