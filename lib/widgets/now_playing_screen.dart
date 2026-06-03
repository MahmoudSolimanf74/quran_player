import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/track.dart';
import '../viewmodels/music_player_viewmodel.dart';
import 'player_controls.dart';
import 'progress_bar.dart';

class NowPlayingScreen extends StatelessWidget {
  final Track track;
  final Duration progress;
  final Duration duration;
  final bool isPlaying;
  final VoidCallback onClose;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final RepeatMode repeatMode;
  final VoidCallback toggleRepeat;
  final bool isShuffled;
  final VoidCallback toggleShuffle;
  final ValueChanged<Duration> onSeek;

  const NowPlayingScreen({
    Key? key,
    required this.track,
    required this.progress,
    required this.duration,
    required this.isPlaying,
    required this.onClose,
    required this.onTogglePlay,
    required this.onNext,
    required this.onPrev,
    required this.repeatMode,
    required this.toggleRepeat,
    required this.isShuffled,
    required this.toggleShuffle,
    required this.onSeek,
  }) : super(key: key);

  String _formatRemainingTime(Duration d) {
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

  void _showSleepTimerBottomSheet(BuildContext context, MusicPlayerViewModel vm) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return Consumer<MusicPlayerViewModel>(
          builder: (context, currentVm, _) {
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.6,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        'مؤقت النوم',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (currentVm.isSleepTimerActive) ...[
                        ListTile(
                          leading: const Icon(Icons.timer_off, color: Colors.redAccent),
                          title: const Text(
                            'إيقاف المؤقت',
                            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                          ),
                          onTap: () {
                            currentVm.cancelSleepTimer();
                            Navigator.pop(context);
                          },
                        ),
                        Divider(color: textColor.withOpacity(0.1)),
                      ],
                      _buildTimerOption(context, currentVm, '5 دقائق', const Duration(minutes: 5)),
                      _buildTimerOption(context, currentVm, '10 دقائق', const Duration(minutes: 10)),
                      _buildTimerOption(context, currentVm, '15 دقيقة', const Duration(minutes: 15)),
                      _buildTimerOption(context, currentVm, '30 دقيقة', const Duration(minutes: 30)),
                      _buildTimerOption(context, currentVm, '45 دقيقة', const Duration(minutes: 45)),
                      _buildTimerOption(context, currentVm, '60 دقيقة', const Duration(minutes: 60)),
                      ListTile(
                        leading: Icon(Icons.edit, color: theme.primaryColor),
                        title: Text(
                          'مدة مخصصة...',
                          style: TextStyle(color: textColor),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          _showCustomTimerDialog(context, currentVm);
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTimerOption(
      BuildContext context, MusicPlayerViewModel vm, String title, Duration duration) {
    final theme = Theme.of(context);
    final isSelected = vm.isSleepTimerActive && vm.sleepTimerDuration == duration;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    return ListTile(
      leading: Icon(
        Icons.access_time,
        color: isSelected ? theme.primaryColor : Colors.grey,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? theme.primaryColor : textColor,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      onTap: () {
        vm.startSleepTimer(duration);
        Navigator.pop(context);
      },
    );
  }

  void _showCustomTimerDialog(BuildContext context, MusicPlayerViewModel vm) {
    final controller = TextEditingController();
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'تحديد مدة مخصصة',
            textAlign: TextAlign.right,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              hintText: 'المدة بالدقائق (مثال: 90)',
              hintStyle: const TextStyle(color: Colors.grey),
              filled: true,
              fillColor: theme.scaffoldBackgroundColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
            textAlign: TextAlign.right,
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                final mins = int.tryParse(controller.text);
                if (mins != null && mins > 0) {
                  vm.startSleepTimer(Duration(minutes: mins));
                  Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('بدء المؤقت'),
            ),
          ],
        );
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<MusicPlayerViewModel>(context);
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final subTextColor = textColor.withOpacity(0.6);
    final isDark = theme.brightness == Brightness.dark;

    // primary background gradient glow
    final bgGradient = Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            track.gradientFrom.withOpacity(isDark ? 0.35 : 0.15),
            track.gradientTo.withOpacity(0)
          ],
          center: const Alignment(0, -0.5),
          radius: 1.5,
        ),
      ),
    );

    // background overlay matching the theme scaffold background
    final bgOverlay = Container(color: theme.scaffoldBackgroundColor);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: Stack(
        children: [
          // dark overlay then glow on top
          Positioned.fill(child: bgOverlay),
          Positioned.fill(child: bgGradient),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // handle / safety area
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragEnd: (details) {
                    if (details.primaryVelocity != null &&
                        details.primaryVelocity! > 300) {
                       onClose();
                    }
                  },
                  child: Column(
                    children: [
                      const SizedBox(height: 16),
                      // small drag indicator
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: textColor.withOpacity(0.25),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.keyboard_arrow_down,
                                color: textColor,
                                size: 28,
                              ),
                              onPressed: onClose,
                            ),
                            if (vm.isSleepTimerActive && vm.sleepTimerRemaining != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: theme.primaryColor.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: theme.primaryColor.withOpacity(0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.snooze,
                                      color: theme.primaryColor,
                                      size: 14,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _formatRemainingTime(vm.sleepTimerRemaining!),
                                      style: TextStyle(
                                        color: theme.primaryColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            IconButton(
                              icon: Icon(
                                vm.isSleepTimerActive ? Icons.snooze : Icons.access_time,
                                color: vm.isSleepTimerActive ? theme.primaryColor : textColor,
                                size: 24,
                              ),
                              onPressed: () => _showSleepTimerBottomSheet(context, vm),
                              tooltip: 'مؤقت النوم',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // album art placeholder
                Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [track.gradientFrom, track.gradientTo],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: [
                      BoxShadow(
                        color: track.gradientFrom.withOpacity(isDark ? 0.4 : 0.2),
                        blurRadius: 40,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Text(
                    track.title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: ProgressBar(
                    progress: progress,
                    duration: duration,
                    onSeek: onSeek,
                  ),
                ),
                const SizedBox(height: 24),
                PlayerControls(
                  isPlaying: isPlaying,
                  togglePlay: onTogglePlay,
                  next: onNext,
                  prev: onPrev,
                  repeatMode: repeatMode,
                  toggleRepeat: toggleRepeat,
                  isShuffled: isShuffled,
                  toggleShuffle: toggleShuffle,
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          vm.volume == 0.0 ? Icons.volume_mute : Icons.volume_up,
                          color: subTextColor,
                          size: 20,
                        ),
                        onPressed: () {
                          vm.setVolume(vm.volume > 0.0 ? 0.0 : 1.0);
                        },
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: theme.primaryColor,
                            inactiveTrackColor: textColor.withOpacity(0.15),
                            thumbColor: textColor,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                          ),
                          child: Slider(
                            value: vm.volume,
                            min: 0.0,
                            max: 1.0,
                            onChanged: (val) {
                              vm.setVolume(val);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
