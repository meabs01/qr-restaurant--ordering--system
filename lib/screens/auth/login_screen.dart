import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../services/secure_token_storage_service.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import 'forgot_password_screen.dart';

/// Single login screen for all roles. Admin / dispatcher / waiter log in
/// directly; customers who haven't verified their email are rejected by
/// the backend with a clear error.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _storage = const SecureTokenStorageService();

  bool _obscure = true;
  bool _remember = true; // default ON; we keep sessions either way
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _loadRemember();
  }

  Future<void> _loadRemember() async {
    final remembered = await _storage.readRememberedEmail();
    final keep = await _storage.readRememberFlag();
    if (!mounted) return;
    setState(() {
      if (remembered != null) _emailController.text = remembered;
      if (keep != null) _remember = keep;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isLoading = auth.status == AuthStatus.loading;

    return Scaffold(
      appBar: AppBar(title: const BrandLogo(), centerTitle: true),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 32),
              const Text('Welcome Back',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Sign in to continue', textAlign: TextAlign.center),
              const SizedBox(height: 32),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email Address'),
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'Enter a valid email.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    icon: Icon(_obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Required.' : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Checkbox(
                    value: _remember,
                    activeColor: AppColors.primary,
                    onChanged: (v) async {
                      setState(() => _remember = v ?? false);
                      await _storage.writeRememberFlag(_remember);
                    },
                  ),
                  const Text('Remember me'),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ForgotPasswordScreen())),
                    child: const Text('Forgot password?'),
                  ),
                ],
              ),
              if (auth.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(auth.errorMessage!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                text: isLoading ? 'Signing in…' : 'Login',
                onPressed: isLoading || !_ready ? null : _submit,
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: isLoading ? null : () => context.go('/register'),
                child: const Text("Don't have an account? Sign up"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<AuthProvider>();
    // Persist the email for next time regardless of outcome.
    await _storage.writeRememberedEmail(_emailController.text.trim());
    try {
      await provider.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } catch (_) {}
  }
}