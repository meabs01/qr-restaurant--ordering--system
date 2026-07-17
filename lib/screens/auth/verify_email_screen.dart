import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';

/// 6-digit verification code screen (locked-in spec). Reachable only when
/// the AuthProvider is in `awaitingVerification` after a customer signup.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());
  bool _resendCooldown = false;
  Timer? _cooldownTimer;
  int _secondsLeft = 0;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    _cooldownTimer?.cancel();
    super.dispose();
  }

  String get _code => _controllers.map((c) => c.text).join();

  @override
  void initState() {
    super.initState();
    // Auto-paste: if the user just copied the code (email app / SMS), fill it
    // in and submit automatically.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryAutoPaste());
  }

  Future<void> _tryAutoPaste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    final digits = RegExp(r'^\d{6}$').hasMatch(text) ? text : null;
    // Also tolerate "Your code is 123456" style clips by extracting digits.
    final extracted = digits ?? RegExp(r'(\d{6})').firstMatch(text)?.group(1);
    if (extracted == null || extracted.length != 6) return;
    for (var i = 0; i < 6; i++) {
      _controllers[i].text = extracted[i];
    }
    if (!mounted) return;
    setState(() {});
    await _submit();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final email = auth.pendingVerificationEmail ?? '';
    final isLoading = auth.status == AuthStatus.loading;

    return Scaffold(
      appBar: AppBar(
        title: const BrandLogo(),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              const Text(
                'Verify your email',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'We sent a 6-digit code to\n$email',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(6, (i) => _buildDigitBox(i)),
              ),
              if (auth.errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  auth.errorMessage!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                text: isLoading ? 'Verifying…' : 'Verify',
                onPressed: (_code.length == 6 && !isLoading) ? _submit : null,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _resendCooldown ? null : _resend,
                child: Text(_resendCooldown
                    ? 'Resend in ${_secondsLeft}s'
                    : 'Resend code'),
              ),
              TextButton(
                onPressed: () {
                  auth.cancelVerification();
                  context.go('/login');
                },
                child: const Text('Use a different email'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDigitBox(int index) {
    return SizedBox(
      width: 44,
      child: TextField(
        controller: _controllers[index],
        focusNode: _focusNodes[index],
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(1)],
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        decoration: const InputDecoration(counterText: ''),
        onChanged: (value) {
          if (value.isNotEmpty && index < 5) {
            _focusNodes[index + 1].requestFocus();
          } else if (value.isEmpty && index > 0) {
            _focusNodes[index - 1].requestFocus();
          }
          if (_code.length == 6) _submit();
        },
      ),
    );
  }

  Future<void> _submit() async {
    if (_code.length != 6) return;
    try {
      await context.read<AuthProvider>().verifyEmail(code: _code);
    } catch (_) {
      // error already shown
    }
  }

  Future<void> _resend() async {
    await context.read<AuthProvider>().resendVerificationCode();
    if (!mounted) return;
    setState(() => _resendCooldown = true);
    _secondsLeft = 30;
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _secondsLeft -= 1;
        if (_secondsLeft <= 0) {
          t.cancel();
          _resendCooldown = false;
        }
      });
    });
  }
}