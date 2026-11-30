import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Unified inline spinning loader used across the app for API action calls
/// (such as toggling favorites, submitting forms, or deleting items).
///
/// Full-screen, list, and image loading states use shimmer skeletons from
/// `skeleton_loaders.dart` instead of spinners.
class AppLoader extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final Color color;

  const AppLoader({
    super.key,
    this.size = 20,
    this.strokeWidth = 2.2,
    this.color = AppColors.sunriseGold,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}
