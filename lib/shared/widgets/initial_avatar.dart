import 'package:flutter/material.dart';

class InitialAvatar extends StatelessWidget {
  const InitialAvatar({required this.name, this.radius = 20, super.key});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final text = name.trim();
    final initial = text.isNotEmpty ? text[0].toUpperCase() : '?';
    final seed = text.hashCode;
    final hue = (seed % 360).toDouble();
    final color = HSLColor.fromAHSL(1, hue, 0.55, 0.48).toColor();

    return Semantics(
      label: 'Avatar for $name',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: color,
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
