import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as path;
import '../models/playlist.dart';
import '../models/track.dart';
import '../viewmodels/music_player_viewmodel.dart';
import 'equalizer_visualizer.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final Playlist playlist;
  final Color gradientFrom;
  final Color gradientTo;

  const PlaylistDetailScreen({
    Key? key,
    required this.playlist,
    required this.gradientFrom,
    required this.gradientTo,
  }) : super(key: key);

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  late ScrollController _scrollController;
  bool _isCollapsed = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    const collapsedOffset = 280 - kToolbarHeight - 24;
    if (_scrollController.hasClients) {
      final isCollapsed = _scrollController.offset > collapsedOffset;
      if (isCollapsed != _isCollapsed) {
        setState(() {
          _isCollapsed = isCollapsed;
        });
      }
    }
  }

  List<Track> _resolvePlaylistTracks(MusicPlayerViewModel vm, Playlist playlist) {
    final list = <Track>[];
    for (final pathStr in playlist.trackPaths) {
      final libTrackIndex = vm.libraryTracks.indexWhere((t) => t.filePath == pathStr);
      if (libTrackIndex != -1) {
        list.add(vm.libraryTracks[libTrackIndex]);
      } else {
        // Fallback for tracks that exist on disk but are outside current folder
        final file = File(pathStr);
        if (file.existsSync()) {
          final idx = list.length;
          final gradient = kGradients[idx % kGradients.length];
          list.add(
            Track(
              id: path.basenameWithoutExtension(pathStr),
              title: path.basenameWithoutExtension(pathStr),
              duration: Duration.zero, // Default
              gradientFrom: gradient[0],
              gradientTo: gradient[1],
              filePath: pathStr,
            ),
          );
        }
      }
    }
    return list;
  }

  void _showRemoveConfirmationDialog(
    BuildContext context,
    MusicPlayerViewModel vm,
    Playlist playlist,
    Track track,
  ) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'تأكيد الإزالة',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
          content: Text(
            'هل أنت متأكد من رغبتك في إزالة "${track.title}" من هذه القائمة؟',
            style: const TextStyle(
              fontFamily: 'Cairo',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  color: theme.textTheme.bodyMedium?.color?.withOpacity(0.6) ?? Colors.grey,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                vm.removeTrackFromPlaylist(playlist.id, track.filePath);
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'إزالة',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTracksDialog(BuildContext context, MusicPlayerViewModel vm, Playlist playlist) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddTracksBottomSheet(
        playlist: playlist,
        viewModel: vm,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<MusicPlayerViewModel>(context);
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    
    // Find the latest state of the playlist in case tracks were removed
    final latestPlaylistIndex = vm.playlists.indexWhere((p) => p.id == widget.playlist.id);
    final activePlaylist = latestPlaylistIndex != -1 ? vm.playlists[latestPlaylistIndex] : widget.playlist;
    final resolvedTracks = _resolvePlaylistTracks(vm, activePlaylist);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // Elegant Sliver App Bar with Playlist Gradient Cover
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: theme.scaffoldBackgroundColor,
            foregroundColor: _isCollapsed
                ? theme.appBarTheme.foregroundColor
                : Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                activePlaylist.name,
                style: TextStyle(
                  color: _isCollapsed
                      ? theme.appBarTheme.foregroundColor
                      : Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                  fontFamily: 'Cairo',
                  shadows: _isCollapsed
                      ? null
                      : const [Shadow(color: Colors.black, blurRadius: 6)],
                ),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [widget.gradientFrom, widget.gradientTo],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        theme.scaffoldBackgroundColor.withValues(alpha: 0.85),
                        Colors.transparent,
                      ],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.my_library_music,
                      color: Colors.white70,
                      size: 72,
                    ),
                  ),
                ),
              ),
            ),
          ),
          
          // Action controls: Play All & Add Tracks
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  Text(
                    '${resolvedTracks.length} ملف صوتي',
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.6),
                      fontSize: 16,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _showAddTracksDialog(context, vm, activePlaylist),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.secondary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'إضافة سور',
                          style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                        ),
                      ),
                      if (resolvedTracks.isNotEmpty)
                        ElevatedButton.icon(
                          onPressed: () {
                            vm.playPlaylist(activePlaylist);
                            vm.showNowPlaying = true;
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow, size: 18),
                          label: const Text(
                            'تشغيل الكل',
                            style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // List of tracks inside the playlist
          resolvedTracks.isEmpty
              ? SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'لا توجد ملفات صوتية في هذه القائمة بعد',
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.6),
                            fontSize: 16,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => _showAddTracksDialog(context, vm, activePlaylist),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.secondary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text(
                            'إضافة سور',
                            style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final track = resolvedTracks[index];
                      final isPlaying = vm.isPlaying &&
                          vm.currentTrack?.filePath == track.filePath &&
                          vm.activePlaylistId == activePlaylist.id;
                      final isActive = vm.currentTrack?.filePath == track.filePath &&
                          vm.activePlaylistId == activePlaylist.id;

                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? theme.primaryColor.withValues(alpha: 0.12)
                              : theme.cardColor,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [track.gradientFrom, track.gradientTo],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: isActive
                                ? Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.4),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Center(
                                      child: isPlaying
                                          ? const EqualizerVisualizer(
                                              color: Colors.white,
                                              width: 18,
                                              height: 18,
                                            )
                                          : const Icon(
                                              Icons.play_arrow,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                    ),
                                  )
                                : null,
                          ),
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isActive ? theme.primaryColor : textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: track.duration != Duration.zero
                              ? Text(
                                  _formatDuration(track.duration),
                                  style: TextStyle(
                                    color: textColor.withValues(alpha: 0.6),
                                    fontSize: 12,
                                  ),
                                )
                              : null,
                          trailing: IconButton(
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                            onPressed: () {
                              _showRemoveConfirmationDialog(context, vm, activePlaylist, track);
                            },
                            tooltip: 'إزالة من القائمة',
                          ),
                          onTap: () {
                            vm.playPlaylist(activePlaylist, initialIndex: index);
                            vm.showNowPlaying = true;
                          },
                        ),
                      );
                    },
                    childCount: resolvedTracks.length,
                  ),
                ),
                
          // extra spacer at bottom
          const SliverToBoxAdapter(
            child: SizedBox(height: 120),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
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

class AddTracksBottomSheet extends StatefulWidget {
  final Playlist playlist;
  final MusicPlayerViewModel viewModel;

  const AddTracksBottomSheet({
    Key? key,
    required this.playlist,
    required this.viewModel,
  }) : super(key: key);

  @override
  State<AddTracksBottomSheet> createState() => _AddTracksBottomSheetState();
}

class _AddTracksBottomSheetState extends State<AddTracksBottomSheet> {
  String _searchQuery = '';
  final Set<Track> _selectedTracks = {};

  @override
  Widget build(BuildContext context) {
    // Get all library tracks that are not already in this playlist
    final existingPaths = Set<String>.from(widget.playlist.trackPaths);
    final availableTracks = widget.viewModel.libraryTracks
        .where((t) => !existingPaths.contains(t.filePath))
        .toList();

    // Filter by search query
    final filteredTracks = availableTracks.where((t) {
      final query = _searchQuery.toLowerCase();
      return t.title.toLowerCase().contains(query);
    }).toList();

    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          // Indicator bar
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: textColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'إضافة سور للقائمة',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedTracks.length == filteredTracks.length) {
                        _selectedTracks.clear();
                      } else {
                        _selectedTracks.addAll(filteredTracks);
                      }
                    });
                  },
                  child: Text(
                    _selectedTracks.length == filteredTracks.length
                        ? 'إلغاء تحديد الكل'
                        : 'تحديد الكل',
                    style: TextStyle(
                      color: theme.primaryColor,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
              },
              style: TextStyle(color: textColor),
              decoration: InputDecoration(
                hintText: 'ابحث عن سورة...',
                hintStyle: TextStyle(color: textColor.withValues(alpha: 0.4), fontFamily: 'Cairo'),
                prefixIcon: Icon(Icons.search, color: textColor.withValues(alpha: 0.4)),
                filled: true,
                fillColor: theme.scaffoldBackgroundColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Track List
          Expanded(
            child: filteredTracks.isEmpty
                ? Center(
                    child: Text(
                      availableTracks.isEmpty
                          ? 'جميع السور مضافة بالفعل لهذه القائمة'
                          : 'لا توجد نتائج للبحث',
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.5),
                        fontSize: 16,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filteredTracks.length,
                    itemBuilder: (context, index) {
                      final track = filteredTracks[index];
                      final isSelected = _selectedTracks.contains(track);
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.primaryColor.withValues(alpha: 0.12)
                              : theme.scaffoldBackgroundColor.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: CheckboxListTile(
                          activeColor: theme.primaryColor,
                          checkColor: theme.brightness == Brightness.dark ? Colors.black : Colors.white,
                          value: isSelected,
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                _selectedTracks.add(track);
                              } else {
                                _selectedTracks.remove(track);
                              }
                            });
                          },
                          title: Text(
                            track.title,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          secondary: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [track.gradientFrom, track.gradientTo],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          // Action Button
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _selectedTracks.isEmpty
                        ? null
                        : () async {
                            for (final track in _selectedTracks) {
                              await widget.viewModel.addTrackToPlaylist(
                                widget.playlist.id,
                                track,
                              );
                            }
                            if (mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تم إضافة ${_selectedTracks.length} سور بنجاح',
                                    style: const TextStyle(fontFamily: 'Cairo'),
                                  ),
                                  backgroundColor: theme.colorScheme.secondary,
                                ),
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.secondary,
                      disabledBackgroundColor: textColor.withValues(alpha: 0.05),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: textColor.withValues(alpha: 0.24),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _selectedTracks.isEmpty
                          ? 'إضافة السور المحددة'
                          : 'إضافة ${_selectedTracks.length} سور',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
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
