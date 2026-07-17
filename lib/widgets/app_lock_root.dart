import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/auth/app_lock_screen.dart';
import '../services/app_lock_service.dart';

/// Watches app lifecycle events (paused / resumed) and translates them to
/// [AppLockService] calls. Plumbed into `MaterialApp.router(builder: ...)`
/// so the lock screen overlays every route.
class AppLockRoot extends StatefulWidget {
  const AppLockRoot({super.key, required this.child});
  final Widget child;

  @override
  State<AppLockRoot> createState() => _AppLockRootState();
}

class _AppLockRootState extends State<AppLockRoot>
    with WidgetsBindingObserver {
  late final AppLockService _service;

  @override
  void initState() {
    super.initState();
    _service = context.read<AppLockService>();
    WidgetsBinding.instance.addObserver(this);
    // Re-load settings whenever the user reopens the Account page; the
    // provider also stays warm, so this is cheap.
    _service.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_shouldTrack()) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.inactive:
        _service.recordBackground();
        break;
      case AppLifecycleState.resumed:
        _service.evaluateOnResume();
        break;
      case AppLifecycleState.detached:
        break;
    }
  }

  /// Only honour the lifecycle lock when a user is signed in. The lock
  /// screen itself is gated by [AppLockService.isLocked], but this avoids
  /// stamping the background time on the login screen.
  bool _shouldTrack() {
    final auth = context.read<AuthProvider>();
    return auth.isAuthenticated;
  }

  @override
  Widget build(BuildContext context) {
    final locked = context.watch<AppLockService>().isLocked;
    return Stack(
      children: [
        widget.child,
        if (locked)
          const Positioned.fill(
            child: Material(child: AppLockScreen()),
          ),
      ],
    );
  }
}