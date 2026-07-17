import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

/// Toast variant → icon + accent color.
enum ToastType { success, error, info, warning }

/// Shows a classy, animated toast that slides down from the top-center of the
/// screen, auto-dismisses after 3s, and has an X close button. Works from any
/// build context by inserting a root overlay entry.
///
///   showMelodianToast(context, 'Order placed', type: ToastType.success);
void showMelodianToast(
  BuildContext context,
  String message, {
  ToastType type = ToastType.info,
  String? title,
  Duration duration = const Duration(seconds: 3),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _ToastHost(
      message: message,
      title: title,
      type: type,
      duration: duration,
      onDismiss: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _ToastHost extends StatefulWidget {
  const _ToastHost({
    required this.message,
    required this.title,
    required this.type,
    required this.duration,
    required this.onDismiss,
  });

  final String message;
  final String? title;
  final ToastType type;
  final Duration duration;
  final VoidCallback onDismiss;

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 240),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
    Future.delayed(widget.duration, _dismiss);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (!mounted) return;
    _ctrl.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Positioned(
      top: media.padding.top + 12,
      left: 0,
      right: 0,
      child: SafeArea(
        top: false,
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: _ToastCard(
                message: widget.message,
                title: widget.title,
                type: widget.type,
                onClose: _dismiss,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    required this.message,
    required this.title,
    required this.type,
    required this.onClose,
  });

  final String message;
  final String? title;
  final ToastType type;
  final VoidCallback onClose;

  ({Color accent, Color bg, IconData icon}) get _style {
    switch (type) {
      case ToastType.success:
        return (accent: Colors.green, bg: Colors.green, icon: Icons.check_circle_rounded);
      case ToastType.error:
        return (accent: Colors.red, bg: Colors.red, icon: Icons.cancel_rounded);
      case ToastType.warning:
        return (accent: Colors.orange, bg: Colors.orange, icon: Icons.warning_amber_rounded);
      case ToastType.info:
        return (accent: AppColors.primary, bg: AppColors.primary, icon: Icons.info_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _style;
    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 380),
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border(left: BorderSide(color: s.accent, width: 4)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: s.bg.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(s.icon, color: s.accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null)
                    Text(title!,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(
                    message,
                    style: TextStyle(
                        fontSize: title == null ? 13.5 : 12.5,
                        color: AppColors.textDark),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close, size: 18),
              color: AppColors.textLight,
              splashRadius: 18,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }
}
