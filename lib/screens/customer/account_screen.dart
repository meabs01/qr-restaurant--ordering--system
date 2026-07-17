import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/user_role.dart';
import '../../providers/auth_provider.dart';
import '../../services/app_lock_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/melodian_toast.dart';
import '../../widgets/primary_button.dart';
import '../auth/app_lock_setup_sheet.dart';
import '../auth/change_password_screen.dart';

/// Account hub — profile view/edit, change-password, app-lock settings,
/// menu share token, and logout. Works for every signed-in role; the
/// customer-only "menu share token" section is gated on role.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _editing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    // Make sure the app-lock service has the latest settings on reopen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppLockService>().load();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    try {
      await context.read<AuthProvider>().updateProfile(
            fullName: _nameController.text.trim(),
            phone: _phoneController.text.trim(),
          );
      if (!mounted) return;
      setState(() => _editing = false);
      showMelodianToast(context, 'Profile updated', type: ToastType.success);
    } catch (e) {
      if (mounted) {
        showMelodianToast(context, '$e', type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelEdit() {
    final user = context.read<AuthProvider>().user;
    _nameController.text = user?.fullName ?? '';
    _phoneController.text = user?.phone ?? '';
    setState(() => _editing = false);
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<AppLockService>().wipeSettings();
      if (!mounted) return;
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) {
      return const EmptyState(
        icon: Icons.person_off_outlined,
        title: 'Not signed in',
      );
    }
    final lock = context.watch<AppLockService>();
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _Section(title: 'Profile'),
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _Row(
                    icon: Icons.person_outline,
                    label: 'Full name',
                    child: _editing
                        ? Expanded(
                            child: TextField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                              ),
                            ),
                          )
                        : Expanded(
                            child: Text(
                              user.fullName,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                  ),
                  const Divider(height: 24),
                  _Row(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    child: _editing
                        ? Expanded(
                            child: TextField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                              ),
                            ),
                          )
                        : Expanded(
                            child: Text(user.phone?.isNotEmpty == true
                                ? user.phone!
                                : '—'),
                          ),
                  ),
                  const Divider(height: 24),
                  _Row(
                    icon: Icons.alternate_email,
                    label: 'Email',
                    child: Expanded(
                      child: Text(
                        user.email,
                        style: const TextStyle(color: AppColors.textLight),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_editing)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving ? null : _cancelEdit,
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PrimaryButton(
                            text: _saving ? 'Saving…' : 'Save',
                            onPressed: _saving ? null : _saveProfile,
                          ),
                        ),
                      ],
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _editing = true),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit profile'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _Section(title: 'Security'),
          Card(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                  title: const Text('Change password'),
                  subtitle: const Text('Use a strong, new password'),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textLight),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen(),
                  )),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Section(title: 'App Lock'),
          _AppLockCard(lock: lock),
          if (user.role == UserRole.customer) ...[
            const SizedBox(height: 16),
            _Section(title: 'Share menu'),
            _ShareTokenCard(token: user.menuShareToken),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: AppColors.textLight,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.child});
  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.textLight),
        const SizedBox(width: 12),
        SizedBox(
          width: 84,
          child: Text(label,
              style: const TextStyle(color: AppColors.textLight, fontSize: 13)),
        ),
        child,
      ],
    );
  }
}

class _AppLockCard extends StatelessWidget {
  const _AppLockCard({required this.lock});
  final AppLockService lock;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.lock_rounded, color: AppColors.primary),
              title: const Text('App Lock'),
              subtitle: const Text(
                  'Require a PIN or fingerprint when you return to the app'),
              value: lock.enabled,
              onChanged: (v) => _toggleLock(context, v),
            ),
            if (lock.enabled) ...[
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.fingerprint),
                title: const Text('Use fingerprint'),
                trailing: Switch(
                  value: lock.biometricEnabled,
                  activeThumbColor: AppColors.primary,
                  onChanged: lock.biometricsAvailable
                      ? (v) => lock.setBiometricEnabled(v)
                      : null,
                ),
                enabled: lock.biometricsAvailable,
                subtitle: Text(
                  lock.biometricsAvailable
                      ? 'Unlock with biometrics'
                      : 'Biometrics not available on this device',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('Auto-lock after'),
                trailing: DropdownButton<AppLockTimeout>(
                  value: lock.timeout,
                  underline: const SizedBox.shrink(),
                  items: AppLockTimeout.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.label),
                          ))
                      .toList(),
                  onChanged: (t) {
                    if (t != null) lock.setTimeout(t);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.password_outlined),
                title: Text(lock.pinHash == null
                    ? 'Set a PIN'
                    : 'Change PIN'),
                trailing: const Icon(Icons.chevron_right, color: AppColors.textLight),
                onTap: () => AppLockSetupSheet.show(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _toggleLock(BuildContext context, bool enable) async {
    if (enable) {
      // A PIN MUST exist before the lock can engage — otherwise the app
      // would lock with no way back in. So force PIN setup first, and only
      // flip the switch on if a PIN was actually saved.
      if (lock.pinHash == null) {
        await AppLockSetupSheet.show(context);
        if (lock.pinHash != null) {
          await lock.setEnabled(true);
        } else {
          // User cancelled setup — keep the lock off and tell them why.
          if (context.mounted) {
            showMelodianToast(
              context,
              'Set a 4-digit PIN to turn on App Lock',
              type: ToastType.info,
            );
          }
        }
      } else {
        await lock.setEnabled(true);
      }
    } else {
      await lock.setEnabled(false);
    }
  }
}

class _ShareTokenCard extends StatelessWidget {
  const _ShareTokenCard({required this.token});
  final String? token;

  @override
  Widget build(BuildContext context) {
    if (token == null || token!.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.share_outlined),
          title: Text('Menu share token'),
          subtitle: Text('Not available'),
        ),
      );
    }
    return Card(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.share_outlined, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Menu share token',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    token!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppColors.textLight,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Copy',
              icon: const Icon(Icons.copy, size: 20),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: token!));
                if (context.mounted) {
                  showMelodianToast(context, 'Token copied to clipboard',
                      type: ToastType.success);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}