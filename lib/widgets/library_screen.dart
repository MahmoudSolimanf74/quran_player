import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/track.dart';
import '../viewmodels/music_player_viewmodel.dart';
import '../features/downloader/presentation/youtube_download_screen.dart';
import 'track_item.dart';

class LibraryScreen extends StatefulWidget {
  final List<Track> tracks;
  final Track? currentTrack;
  final bool isPlaying;
  final Function(Track) onTrackSelected;
  final VoidCallback onOpenNowPlaying;
  final VoidCallback onPickFolder;

  const LibraryScreen({
    Key? key,
    required this.tracks,
    required this.currentTrack,
    required this.isPlaying,
    required this.onTrackSelected,
    required this.onOpenNowPlaying,
    required this.onPickFolder,
  }) : super(key: key);

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _search = '';

  void _showThemeSelectionDialog(BuildContext context, MusicPlayerViewModel vm) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              Text(
                'تغيير مظهر التطبيق',
                style: TextStyle(
                  color: textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              _buildThemeOption(context, vm, AppThemeMode.black, 'الأسود الداكن', const Color(0xFF070707)),
              _buildThemeOption(context, vm, AppThemeMode.white, 'الأبيض الفاتح', const Color(0xFFF9F9F9)),
              _buildThemeOption(context, vm, AppThemeMode.grey, 'الرمادي الكلاسيكي', const Color(0xFF212121)),
              _buildThemeOption(context, vm, AppThemeMode.beige, 'البيج الدافئ', const Color(0xFFF5F2EB)),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    MusicPlayerViewModel vm,
    AppThemeMode mode,
    String title,
    Color previewBg,
  ) {
    final theme = Theme.of(context);
    final isSelected = vm.appThemeMode == mode;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;

    return ListTile(
      leading: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: previewBg,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? theme.primaryColor : Colors.grey.withOpacity(0.5),
            width: isSelected ? 2 : 1,
          ),
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? theme.primaryColor : textColor,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: isSelected ? Icon(Icons.check, color: theme.primaryColor) : null,
      onTap: () {
        vm.setAppThemeMode(mode);
        Navigator.pop(context);
      },
    );
  }

  void _showCreatePlaylistAndAddTrack(
      BuildContext context, MusicPlayerViewModel vm, Track track) {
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
            'إنشاء قائمة تشغيل جديدة',
            textAlign: TextAlign.right,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              hintText: 'اسم القائمة',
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
              onPressed: () async {
                if (controller.text.trim().isNotEmpty) {
                  final name = controller.text.trim();
                  await vm.createPlaylist(name);
                  final newPlaylist = vm.playlists.firstWhere((p) => p.name == name);
                  await vm.addTrackToPlaylist(newPlaylist.id, track);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF2E7D32),
                        content: const Text(
                          'تم إنشاء القائمة وإضافة السورة لها',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('إنشاء وإضافة'),
            ),
          ],
        );
      },
    );
  }

  void _showRenameTrackDialog(
      BuildContext context, MusicPlayerViewModel vm, Track track) {
    final controller = TextEditingController(text: track.title);
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'تعديل اسم الملف',
            textAlign: TextAlign.right,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              hintText: 'اسم الملف الجديد',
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
              onPressed: () async {
                if (controller.text.trim().isNotEmpty) {
                  final newName = controller.text.trim();
                  await vm.renameTrack(track, newName);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF2E7D32),
                        content: const Text(
                          'تم تعديل اسم الملف بنجاح',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('تعديل'),
            ),
          ],
        );
      },
    );
  }

  void _showSelectPlaylistDialog(
      BuildContext context, MusicPlayerViewModel vm, Track track) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'اختر قائمة التشغيل',
            textAlign: TextAlign.right,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
          content: Container(
            width: double.maxFinite,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.4,
            ),
            child: vm.playlists.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد قوائم تشغيل حالية. يرجى إنشاء قائمة أولاً.',
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: vm.playlists.length,
                    itemBuilder: (context, idx) {
                      final p = vm.playlists[idx];
                      return ListTile(
                        leading: Icon(Icons.playlist_play, color: textColor.withOpacity(0.54)),
                        title: Text(
                          p.name,
                          style: TextStyle(color: textColor),
                          textAlign: TextAlign.right,
                        ),
                        onTap: () async {
                          await vm.addTrackToPlaylist(p.id, track);
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: const Color(0xFF2E7D32),
                                content: Text(
                                  'تمت إضافة "${track.title}" إلى القائمة بنجاح',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _showCreatePlaylistAndAddTrack(context, vm, track);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('إنشاء قائمة جديدة'),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteConfirmDialog(
      BuildContext context, MusicPlayerViewModel vm, Track track) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'تأكيد الحذف',
            textAlign: TextAlign.right,
            style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'هل أنت متأكد من حذف سورة "${track.title}" نهائياً من التطبيق ومن وحدة تخزين الجهاز؟ لا يمكن التراجع عن هذا الإجراء.',
            textAlign: TextAlign.right,
            style: TextStyle(color: textColor),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                await vm.deleteTrack(track);
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: const Text(
                        'تم حذف السورة بنجاح',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('تأكيد الحذف'),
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
    final primaryColor = theme.primaryColor;

    final filtered = widget.tracks.where((t) {
      final q = _search.toLowerCase();
      return t.title.toLowerCase().contains(q) ||
          t.id.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: [
          const SizedBox(height: 56),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                Icon(Icons.library_music, color: primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'مكتبة القارئ',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.download_for_offline_outlined, color: textColor),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const YoutubeDownloadScreen(),
                      ),
                    );
                  },
                  tooltip: 'تحميل من اليوتيوب',
                ),
                IconButton(
                  icon: Icon(Icons.palette_outlined, color: textColor),
                  onPressed: () => _showThemeSelectionDialog(context, vm),
                  tooltip: 'تغيير المظهر',
                ),
                IconButton(
                  icon: Icon(Icons.folder_open, color: textColor),
                  onPressed: widget.onPickFolder,
                  tooltip: 'اختر مجلد',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث عن سورة أو قارئ...',
                hintStyle: TextStyle(color: textColor.withOpacity(0.5)),
                prefixIcon: Icon(Icons.search, color: textColor.withOpacity(0.5)),
                filled: true,
                fillColor: theme.cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              style: TextStyle(color: textColor),
              onChanged: (v) => setState(() {
                _search = v;
              }),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'لا يوجد نتائج',
                      style: TextStyle(
                        color: textColor.withOpacity(0.5),
                        fontSize: 16,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final t = filtered[index];
                      return TrackItem(
                        track: t,
                        isActive: widget.currentTrack?.id == t.id,
                        isPlaying:
                            widget.isPlaying && widget.currentTrack?.id == t.id,
                        onTap: () {
                          widget.onTrackSelected(t);
                          widget.onOpenNowPlaying();
                        },
                        trailing: PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert, color: textColor.withOpacity(0.6)),
                          color: theme.cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (val) {
                            if (val == 'add_to_playlist') {
                              _showSelectPlaylistDialog(context, vm, t);
                            } else if (val == 'rename_file') {
                              _showRenameTrackDialog(context, vm, t);
                            } else if (val == 'delete_file') {
                              _showDeleteConfirmDialog(context, vm, t);
                            }
                          },
                          itemBuilder: (context) {
                            return [
                              PopupMenuItem(
                                value: 'add_to_playlist',
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'إضافة إلى قائمة تشغيل',
                                      style: TextStyle(color: textColor),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.playlist_add, color: textColor.withOpacity(0.54), size: 18),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(),
                              PopupMenuItem(
                                value: 'rename_file',
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'تعديل اسم الملف',
                                      style: TextStyle(color: textColor),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.edit, color: textColor.withOpacity(0.54), size: 18),
                                  ],
                                ),
                              ),
                              const PopupMenuDivider(),
                              PopupMenuItem(
                                value: 'delete_file',
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    const Text(
                                      'حذف من الجهاز والتطبيق',
                                      style: TextStyle(color: Colors.redAccent),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.delete_forever, color: Colors.redAccent.withOpacity(0.8), size: 18),
                                  ],
                                ),
                              ),
                            ];
                          },
                        ),
                      );
                    },
                  ),
          ),
          SizedBox(height: widget.currentTrack != null ? 220 : 110), // extra padding for bottom bar & mini player
        ],
      ),
    );
  }
}
