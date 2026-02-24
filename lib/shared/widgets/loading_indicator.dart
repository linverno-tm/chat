import 'package:flutter/material.dart';

class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({this.centered = true, super.key});

  final bool centered;

  @override
  Widget build(BuildContext context) {
    final indicator = const CircularProgressIndicator(strokeWidth: 2.6);
    if (centered) {
      return Center(child: indicator);
    }
    return SizedBox.square(dimension: 24, child: indicator);
  }
}
