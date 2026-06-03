import 'dart:math' as math;
import 'package:flutter/material.dart';

class EqualizerVisualizer extends StatefulWidget {
  final Color color;
  final double width;
  final double height;
  final int barCount;

  const EqualizerVisualizer({
    Key? key,
    this.color = Colors.white,
    this.width = 20,
    this.height = 20,
    this.barCount = 4,
  }) : super(key: key);

  @override
  State<EqualizerVisualizer> createState() => _EqualizerVisualizerState();
}

class _EqualizerVisualizerState extends State<EqualizerVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(widget.barCount, (index) {
              // Custom speed/phase offsets for each bar to look natural
              final double phase = index * (math.pi / 3.0);
              final double value = math.sin(_controller.value * 2.0 * math.pi * 1.5 + phase).abs();
              
              // Map to range [0.15, 1.0] of max height
              final double barHeight = widget.height * (0.15 + 0.85 * value);
              final double barWidth = (widget.width / widget.barCount) - 1.5;

              return Container(
                width: barWidth > 1.0 ? barWidth : 1.0,
                height: barHeight,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(1),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
