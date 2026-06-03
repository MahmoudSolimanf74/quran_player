import 'package:flutter/material.dart';

class ProgressBar extends StatefulWidget {
  final Duration progress;
  final Duration duration;
  final ValueChanged<Duration> onSeek;

  const ProgressBar({
    Key? key,
    required this.progress,
    required this.duration,
    required this.onSeek,
  }) : super(key: key);

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar> {
  bool _dragging = false;
  bool _hovering = false;
  double _localPercent = 0;

  @override
  void initState() {
    super.initState();
    _localPercent = _calcPercent(widget.progress);
  }

  @override
  void didUpdateWidget(covariant ProgressBar old) {
    super.didUpdateWidget(old);
    if (!_dragging) {
      _localPercent = _calcPercent(widget.progress);
    }
  }

  double _calcPercent(Duration d) {
    if (widget.duration.inMilliseconds == 0) return 0;
    return d.inMilliseconds / widget.duration.inMilliseconds;
  }

  void _seekFromPosition(Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox;
    final local = box.globalToLocal(globalPosition);
    final pct = local.dx.clamp(0.0, box.size.width) / box.size.width;
    final newDuration = widget.duration * pct;
    setState(() {
      _localPercent = pct;
    });
    widget.onSeek(newDuration);
  }

  @override
  Widget build(BuildContext context) {
    final thumbVisible = _dragging || _hovering;

    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final inactiveColor = textColor.withOpacity(0.15);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (details) {
          setState(() {
            _dragging = true;
          });
          _seekFromPosition(details.globalPosition);
        },
        onHorizontalDragUpdate: (details) {
          _seekFromPosition(details.globalPosition);
        },
        onHorizontalDragEnd: (details) {
          setState(() {
            _dragging = false;
          });
        },
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth;
                return SizedBox(
                  height: 20,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: inactiveColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: _localPercent,
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: primaryColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      if (thumbVisible)
                        Positioned(
                          left: (_localPercent * barWidth) - 6,
                          top: 4, // (20 height box - 12 height thumb) / 2 = 4 for vertical centering
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: textColor,
                              shape: BoxShape.circle,
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _format(widget.progress),
                  style: TextStyle(fontSize: 12, color: textColor.withOpacity(0.6)),
                ),
                Text(
                  _format(widget.duration),
                  style: TextStyle(fontSize: 12, color: textColor.withOpacity(0.6)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _format(Duration d) {
    if (d.isNegative) {
      d = Duration.zero;
    }
    if (d.inHours > 0) {
      final h = d.inHours;
      final m = d.inMinutes % 60;
      final s = d.inSeconds % 60;
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    } else {
      final m = d.inMinutes;
      final s = d.inSeconds % 60;
      return '$m:${s.toString().padLeft(2, '0')}';
    }
  }
}
