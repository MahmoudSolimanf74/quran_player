import 'package:flutter/material.dart';
import '../models/track.dart';

class MiniPlayer extends StatelessWidget {
  final Track track;
  final bool isPlaying;
  final Duration progress;
  final Duration duration;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onTap;

  const MiniPlayer({
    Key? key,
    required this.track,
    required this.isPlaying,
    required this.progress,
    required this.duration,
    required this.onTogglePlay,
    required this.onNext,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final percent = duration.inMilliseconds > 0
        ? progress.inMilliseconds / duration.inMilliseconds
        : 0.0;

    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final isDark = theme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: theme.cardColor.withOpacity(0.85),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: textColor.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.4 : 0.1),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // progress bar
            Stack(
              children: [
                Container(height: 2, color: textColor.withOpacity(0.05)),
                FractionallySizedBox(
                  widthFactor: percent,
                  child: Container(height: 2, color: primaryColor),
                ),
              ],
            ),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [track.gradientFrom, track.gradientTo],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 14,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    isPlaying ? Icons.pause : Icons.play_arrow,
                    color: textColor,
                  ),
                  onPressed: onTogglePlay,
                ),
                IconButton(
                  icon: Icon(Icons.skip_next, color: textColor),
                  onPressed: onNext,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
