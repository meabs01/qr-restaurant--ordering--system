import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../widgets/brand_logo.dart';

/// First thing the user sees. The Melodian wordmark sits centred on brand
/// orange; the leading "M" carries a white outline so it stays legible.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            BrandLogo(
              fontSize: 44,
              textColor: Colors.white,
              mOutline: Colors.white,
            ),
            const SizedBox(height: 10),
            Text(
              'SCAN  ·  ORDER  ·  SAVOR',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                letterSpacing: 6,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 40),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
