import 'package:chat/shared/theme/app_tokens.dart';
import 'package:flutter/material.dart';

class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.margin,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: margin,
      elevation: AppElevation.medium,
      shadowColor: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.18),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.lg),
      child: Padding(padding: padding, child: child),
    );
  }
}
