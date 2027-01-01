import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roost_app/theme/app_colors.dart';

/// The light surface behind the search bar and quick filters. Soft shadows,
/// which give those controls their depth, cannot be seen on black.
///
/// It reaches under the status bar and turns the status bar icons dark.
class SearchHeaderSurface extends StatelessWidget {
  const SearchHeaderSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.headerTop, AppColors.headerBottom],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: 0.18),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}
