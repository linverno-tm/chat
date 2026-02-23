import 'package:flutter/material.dart';

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    required this.height,
    required this.width,
    this.borderRadius = 8,
    super.key,
  });

  final double height;
  final double width;
  final double borderRadius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    final highlighted = Theme.of(context).colorScheme.surfaceContainer;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(base, highlighted, _controller.value),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
          child: SizedBox(width: widget.width, height: widget.height),
        );
      },
    );
  }
}
