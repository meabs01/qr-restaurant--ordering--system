import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.fontSize = 22,
    this.textColor = AppColors.textDark,
  });

  final double fontSize;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontStyle: FontStyle.italic,
          fontWeight: FontWeight.w800,
        ),
        children: const [
          TextSpan(text: 'M', style: TextStyle(color: AppColors.primary)),
          TextSpan(text: 'elodian'),
        ],
      ),
    );
  }
}
