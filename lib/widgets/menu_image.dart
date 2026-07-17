import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../core/constants/app_colors.dart';

/// Resolves a menu-item image URL. The backend stores relative paths
/// (`/uploads/menu-...jpg`) so the same row works on any host; the app
/// prepends the configured API base URL when rendering. Full URLs and
/// nulls pass through untouched.
String? resolveImageUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
  return '$base$url';
}

/// Renders a menu item's image when present, else a branded placeholder
/// with a food icon. Used everywhere a menu image appears.
class MenuImage extends StatelessWidget {
  const MenuImage({super.key, required this.url, this.size = 56, this.radius = 12});
  final String? url;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final resolved = resolveImageUrl(url);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: resolved == null
            ? Container(
                color: AppColors.primary.withValues(alpha: 0.10),
                child: Icon(Icons.fastfood, color: AppColors.primary, size: size * 0.5),
              )
            : Image.network(
                resolved,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  child: Icon(Icons.broken_image, color: AppColors.primary, size: size * 0.4),
                ),
              ),
      ),
    );
  }
}
