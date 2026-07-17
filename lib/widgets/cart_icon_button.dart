import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_colors.dart';
import '../providers/cart_provider.dart';
import '../screens/customer/cart_screen.dart';

/// Shopping-cart action with a live item-count badge. Watches CartProvider
/// so the badge updates the instant items are added/removed.
class CartIconButton extends StatelessWidget {
  const CartIconButton({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartProvider, int>((p) => p.itemCount);
    return IconButton(
      tooltip: 'Cart',
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.shopping_bag_outlined, color: color),
          if (count > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.all(3),
                constraints: const BoxConstraints(minWidth: 18),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  count > 9 ? '9+' : '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const CartScreen()),
      ),
    );
  }
}
