import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:flutter_media_metadata/flutter_media_metadata.dart';

import '../models/track.dart';
import '../models/playlist.dart';
import '../features/downloader/services/storage_service.dart';

final List<List<Color>> kGradients = [
  [const Color(0xFF667EEA), const Color(0xFF764BA2)],
  [const Color(0xFFFF0844), const Color(0xFFFFB199)],
  [const Color(0xFF4FACFE), const Color(0xFF00F2FE)],
  [const Color(0xFF43E97B), const Color(0xFF38F9D7)],
  [const Color(0xFFFA709A), const Color(0xFFFEED40)],
  [const Color(0xFF30CFD0), const Color(0xFF330867)],
  [const Color(0xFFF6D365), const Color(0xFFFDA085)],
  [const Color(0xFF09203F), const Color(0xFF537895)],
];

class MusicPlayerViewModel extends ChangeNotifier {
  final AudioPlayer _audioPlayer = AudioPlayer();

  List<Track> _libraryTracks = []; // All tracks loaded from the selected folder
  List<Track> _tracks = [];        // Currently active queue
  int _currentIndex = -1;
  bool _isPlaying = false;
  bool _isShuffled = false;
  LoopMode _loopMode = LoopMode.off;
  Duration _progress = Duration.zero;
  Duration _duration = Duration.zero;
  String? _selectedDirectory;

  // Playlists state
  List<Playlist> _playlists = [];
  String? _activePlaylistId;

  // Sleep Timer state
  Timer? _sleepTimer;
  Duration? _sleepTimerRemaining;
  Duration? _sleepTimerDuration;

  // UI state
  bool _showNowPlaying = false;
  double _speed = 1.0;
  DateTime _lastPositionSaveTime = DateTime.fromMillisecondsSinceEpoch(0);

  bool get showNowPlaying => _showNowPlaying;
  set showNowPlaying(bool v) {
    if (_showNowPlaying != v) {
      _showNowPlaying = v;
      notifyListeners();
    }
  }

  /// public getters
  List<Track> get libraryTracks => _libraryTracks;
  List<Track> get tracks => _tracks;
  int get currentIndex => _currentIndex;
  bool get isPlaying => _isPlaying;
  bool get isShuffled => _isShuffled;
  LoopMode get loopMode => _loopMode;
  Duration get progress => _progress;
  Duration get duration => _duration;
  String? get selectedDirectory => _selectedDirectory;
  double get speed => _speed;

  List<Playlist> get playlists => _playlists;
  String? get activePlaylistId => _activePlaylistId;

  bool get isSleepTimerActive => _sleepTimer != null;
  Duration? get sleepTimerRemaining => _sleepTimerRemaining;
  Duration? get sleepTimerDuration => _sleepTimerDuration;

  Track? get currentTrack {
    if (_currentIndex >= 0 && _currentIndex < _tracks.length) {
      return _tracks[_currentIndex];
    }
    return null;
  }

  AudioSource _buildAudioSource(Track t) {
    return AudioSource.file(
      t.filePath,
      tag: MediaItem(
        id: t.filePath,
        album: "تلاوة القرآن الكريم",
        title: t.title,
      ),
    );
  }

  // Duration cache
  Map<String, int> _durationCache = {};

  double get volume => _audioPlayer.volume;

  void setVolume(double val) {
    _audioPlayer.setVolume(val);
  }

  MusicPlayerViewModel() {
    _loadSavedDirectory();
    _loadPlaylists();
    _loadAppThemeMode();
    _setupAudioPlayerListeners();
  }

  void _setupAudioPlayerListeners() {
    _audioPlayer.playerStateStream.listen((s) {
      _isPlaying = s.playing;
      notifyListeners();
    });
    _audioPlayer.currentIndexStream.listen((i) {
      if (i != null) {
        _currentIndex = i;
        notifyListeners();
      }
    });
    _audioPlayer.positionStream.listen((pos) {
      _progress = pos;
      notifyListeners();
      _savePlaybackPosition();
    });
    _audioPlayer.speedStream.listen((s) {
      _speed = s;
      notifyListeners();
    });
    _audioPlayer.durationStream.listen((d) {
      if (d != null) {
        _duration = d;
        notifyListeners();
      }
    });
    _audioPlayer.shuffleModeEnabledStream.listen((e) {
      _isShuffled = e;
      notifyListeners();
    });
    _audioPlayer.loopModeStream.listen((m) {
      _loopMode = m;
      notifyListeners();
    });
    _audioPlayer.volumeStream.listen((v) {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  // --- Duration Cache Logic ---

  Future<void> _loadDurationCache() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('duration_cache');
    if (cached != null) {
      try {
        final Map<String, dynamic> decoded = json.decode(cached);
        _durationCache = decoded.map((key, value) => MapEntry(key, value as int));
      } catch (e) {
        debugPrint("Error decoding duration cache: $e");
      }
    }
  }

  Future<void> _saveDurationCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('duration_cache', json.encode(_durationCache));
  }

  Future<void> _resolveDurationsInBackground(List<Track> list) async {
    bool changed = false;
    int resolvedCount = 0;
    for (var track in list) {
      if (track.duration == Duration.zero) {
        if (_durationCache.containsKey(track.filePath)) {
          final cachedMs = _durationCache[track.filePath];
          if (cachedMs != null) {
            track.duration = Duration(milliseconds: cachedMs);
            changed = true;
            continue;
          }
        }
        try {
          final metadata = await MetadataRetriever.fromFile(File(track.filePath));
          final ms = metadata.trackDuration;
          if (ms != null && ms > 0) {
            final duration = Duration(milliseconds: ms);
            track.duration = duration;
            _durationCache[track.filePath] = ms;
            changed = true;
            resolvedCount++;
            
            // Throttle notifications to prevent UI lagging
            if (resolvedCount % 5 == 0) {
              notifyListeners();
            }
          }
        } catch (e) {
          debugPrint("Error reading duration in background for ${track.filePath}: $e");
        }
      }
    }
    if (changed) {
      notifyListeners();
      await _saveDurationCache();
    }
  }

  // --- Directory Loading ---

  Future<void> _loadSavedDirectory() async {
    await requestPermissions();
    await _loadDurationCache();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('selected_directory');
    if (saved != null && saved.isNotEmpty) {
      _selectedDirectory = saved;
      notifyListeners();
      await _loadFilesFromDirectory(saved);
    }
    await _loadPlaybackSpeed();
    await _loadLastPlayedTrack();
  }

  Future<void> _saveDirectory(String dir) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_directory', dir);
  }

  Future<void> requestPermissions() async {
    if (Platform.isAndroid) {
      try {
        final Map<Permission, PermissionStatus> statuses = await [
          Permission.manageExternalStorage,
          Permission.storage,
          Permission.audio,
        ].request();
        debugPrint("Permissions requested: $statuses");
      } catch (e) {
        debugPrint("Error requesting permissions: $e");
      }
    }
  }

  Future<void> pickFolder() async {
    await requestPermissions();
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected != null) {
      _selectedDirectory = selected;
      notifyListeners();
      await _saveDirectory(selected);
      await _loadFilesFromDirectory(selected);
    }
  }

  Future<void> refreshLibrary() async {
    if (_selectedDirectory != null && _selectedDirectory!.isNotEmpty) {
      await _loadFilesFromDirectory(_selectedDirectory!);
    }
  }

  Future<void> _loadFilesFromDirectory(String dirPath) async {
    final List<File> files = [];

    void scanDir(String pathStr) {
      try {
        final dir = Directory(pathStr);
        if (!dir.existsSync()) return;

        final entities = dir.listSync(recursive: true, followLinks: false);
        for (final entity in entities) {
          if (entity is File) {
            final ext = path.extension(entity.path).toLowerCase();
            if (['.mp3', '.wav', '.flac', '.aac', '.ogg', '.m4a', '.webm'].contains(ext)) {
              files.add(entity);
            }
          }
        }
      } catch (e) {
        debugPrint("Error listing files in directory $pathStr: $e");
      }
    }

    scanDir(dirPath);

    try {
      final youtubeDir = await StorageService().getYoutubeDownloadDirectory();
      if (youtubeDir != dirPath) {
        scanDir(youtubeDir);
      }
    } catch (e) {
      debugPrint("Error resolving YouTube download dir: $e");
    }

    files.sort(
      (a, b) => path.basename(a.path).compareTo(path.basename(b.path)),
    );

    final list = <Track>[];
    for (var i = 0; i < files.length; i++) {
      final file = files[i];
      final cachedMs = _durationCache[file.path];
      final dur = cachedMs != null ? Duration(milliseconds: cachedMs) : Duration.zero;
      final gradient = kGradients[i % kGradients.length];
      list.add(
        Track(
          id: path.basenameWithoutExtension(file.path),
          title: path.basenameWithoutExtension(file.path),
          duration: dur,
          gradientFrom: gradient[0],
          gradientTo: gradient[1],
          filePath: file.path,
        ),
      );
    }

    _libraryTracks = list;
    _tracks = List.from(list);
    _currentIndex = -1;
    _isPlaying = false;
    _activePlaylistId = null;
    notifyListeners();

    if (_tracks.isNotEmpty) {
      final playlist = ConcatenatingAudioSource(
        children: _tracks.map(_buildAudioSource).toList(),
      );
      await _audioPlayer.setAudioSource(playlist);
    }

    // Resolve durations of files that were not cached
    _resolveDurationsInBackground(list);
  }

  // --- Playlist Persistence & Logic ---

  Future<void> _loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('custom_playlists');
      if (saved != null && saved.isNotEmpty) {
        final List decoded = json.decode(saved) as List;
        _playlists = decoded
            .map((item) => Playlist.fromJson(item as Map<String, dynamic>))
            .toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading playlists: $e');
    }
  }

  Future<void> _savePlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(_playlists.map((p) => p.toJson()).toList());
      await prefs.setString('custom_playlists', encoded);
    } catch (e) {
      debugPrint('Error saving playlists: $e');
    }
  }

  Future<void> createPlaylist(String name) async {
    if (name.trim().isEmpty) return;
    final playlist = Playlist(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.trim(),
      trackPaths: [],
    );
    _playlists.add(playlist);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> deletePlaylist(String id) async {
    _playlists.removeWhere((p) => p.id == id);
    if (_activePlaylistId == id) {
      _activePlaylistId = null;
    }
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> renamePlaylist(String id, String newName) async {
    if (newName.trim().isEmpty) return;
    final idx = _playlists.indexWhere((p) => p.id == id);
    if (idx == -1) return;
    _playlists[idx] = _playlists[idx].copyWith(name: newName.trim());
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> addTrackToPlaylist(String playlistId, Track track) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final p = _playlists[idx];
    if (p.trackPaths.contains(track.filePath)) return;

    final updatedPaths = List<String>.from(p.trackPaths)..add(track.filePath);
    _playlists[idx] = p.copyWith(trackPaths: updatedPaths);

    if (_activePlaylistId == playlistId) {
      _tracks.add(track);
      final playlistSource = ConcatenatingAudioSource(
        children: _tracks.map(_buildAudioSource).toList(),
      );
      await _audioPlayer.setAudioSource(playlistSource);
    }

    notifyListeners();
    await _savePlaylists();
  }

  Future<void> removeTrackFromPlaylist(String playlistId, String filePath) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;
    final p = _playlists[idx];

    final updatedPaths = List<String>.from(p.trackPaths)..remove(filePath);
    _playlists[idx] = p.copyWith(trackPaths: updatedPaths);

    if (_activePlaylistId == playlistId) {
      final trackIndex = _tracks.indexWhere((t) => t.filePath == filePath);
      if (trackIndex != -1) {
        _tracks.removeAt(trackIndex);
        if (_currentIndex == trackIndex) {
          if (_tracks.isEmpty) {
            await _audioPlayer.stop();
            _currentIndex = -1;
            _isPlaying = false;
          } else {
            next();
          }
        } else if (_currentIndex > trackIndex) {
          _currentIndex--;
        }

        if (_tracks.isNotEmpty) {
          final playlistSource = ConcatenatingAudioSource(
            children: _tracks.map(_buildAudioSource).toList(),
          );
          await _audioPlayer.setAudioSource(playlistSource);
          if (_currentIndex != -1) {
            await _audioPlayer.seek(Duration.zero, index: _currentIndex);
          }
        }
      }
    }

    notifyListeners();
    await _savePlaylists();
  }

  Future<void> playPlaylist(Playlist playlist, {int initialIndex = 0}) async {
    final list = <Track>[];
    for (final pathStr in playlist.trackPaths) {
      final libTrackIndex = _libraryTracks.indexWhere((t) => t.filePath == pathStr);
      if (libTrackIndex != -1) {
        list.add(_libraryTracks[libTrackIndex]);
      } else {
        final file = File(pathStr);
        if (file.existsSync()) {
          final cachedMs = _durationCache[pathStr];
          final dur = cachedMs != null ? Duration(milliseconds: cachedMs) : Duration.zero;
          final idx = list.length;
          final gradient = kGradients[idx % kGradients.length];
          list.add(
            Track(
              id: path.basenameWithoutExtension(pathStr),
              title: path.basenameWithoutExtension(pathStr),
              duration: dur,
              gradientFrom: gradient[0],
              gradientTo: gradient[1],
              filePath: pathStr,
            ),
          );
        }
      }
    }

    if (list.isEmpty) return;

    _tracks = list;
    _activePlaylistId = playlist.id;
    notifyListeners();

    final playlistSource = ConcatenatingAudioSource(
      children: _tracks.map(_buildAudioSource).toList(),
    );
    await _audioPlayer.setAudioSource(playlistSource);
    await _audioPlayer.seek(Duration.zero, index: initialIndex);
    await _audioPlayer.play();
    _currentIndex = initialIndex;
    _isPlaying = true;
    notifyListeners();

    // Resolve durations of files that were not cached
    _resolveDurationsInBackground(list);
  }

  // --- Player controls overrides ---

  Future<void> playTrack(Track track) async {
    if (_activePlaylistId != null || _tracks.length != _libraryTracks.length) {
      _tracks = List.from(_libraryTracks);
      _activePlaylistId = null;
      final playlist = ConcatenatingAudioSource(
        children: _tracks.map(_buildAudioSource).toList(),
      );
      await _audioPlayer.setAudioSource(playlist);
    }

    final idx = _tracks.indexWhere((t) => t.id == track.id);
    if (idx == -1) return;
    await _audioPlayer.seek(Duration.zero, index: idx);
    await _audioPlayer.play();
    _currentIndex = idx;
    _isPlaying = true;
    notifyListeners();
  }

  void togglePlayPause() {
    if (_isPlaying) {
      _audioPlayer.pause();
    } else {
      _audioPlayer.play();
    }
  }

  void next() => _audioPlayer.seekToNext();

  void prev() {
    if (_progress > const Duration(seconds: 3)) {
      _audioPlayer.seek(Duration.zero);
    } else {
      _audioPlayer.seekToPrevious();
    }
  }

  void seek(Duration d) => _audioPlayer.seek(d);

  void toggleRepeat() {
    final nextMode = _loopMode == LoopMode.off
        ? LoopMode.all
        : _loopMode == LoopMode.all
        ? LoopMode.one
        : LoopMode.off;
    _audioPlayer.setLoopMode(nextMode);
  }

  void toggleShuffle() {
    final should = !_isShuffled;
    _audioPlayer.setShuffleModeEnabled(should);
    if (should) _audioPlayer.shuffle();
  }

  // --- Sleep Timer Logic ---

  void startSleepTimer(Duration duration) {
    cancelSleepTimer();

    _sleepTimerDuration = duration;
    _sleepTimerRemaining = duration;
    notifyListeners();

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepTimerRemaining == null) {
        cancelSleepTimer();
        return;
      }

      final currentRemaining = _sleepTimerRemaining! - const Duration(seconds: 1);
      if (currentRemaining <= Duration.zero) {
        _sleepTimerRemaining = Duration.zero;
        _audioPlayer.pause();
        cancelSleepTimer();
      } else {
        _sleepTimerRemaining = currentRemaining;
        notifyListeners();
      }
    });
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerRemaining = null;
    _sleepTimerDuration = null;
    notifyListeners();
  }

  Future<void> renameTrack(Track track, String newTitle) async {
    if (newTitle.trim().isEmpty) return;
    final file = File(track.filePath);
    if (!file.existsSync()) return;

    final dir = file.parent.path;
    final ext = path.extension(track.filePath);
    final newPath = path.join(dir, '${newTitle.trim()}$ext');

    // Physically rename the file on disk
    try {
      await file.rename(newPath);
    } catch (e) {
      debugPrint('Error renaming file: $e');
      return;
    }

    // Create a new track object with updated path and name
    final updatedTrack = Track(
      id: newTitle.trim(),
      title: newTitle.trim(),
      duration: track.duration,
      gradientFrom: track.gradientFrom,
      gradientTo: track.gradientTo,
      filePath: newPath,
    );

    // Update _libraryTracks
    final libIdx = _libraryTracks.indexWhere((t) => t.filePath == track.filePath);
    if (libIdx != -1) {
      _libraryTracks[libIdx] = updatedTrack;
    }

    // Update _tracks (active queue)
    final trackIdx = _tracks.indexWhere((t) => t.filePath == track.filePath);
    if (trackIdx != -1) {
      _tracks[trackIdx] = updatedTrack;
    }

    // Re-initialize active playing source if this track is currently active or in the playlist
    if (_tracks.isNotEmpty) {
      final currentPlayProgress = _progress;
      final currentIdx = _currentIndex;
      final wasPlaying = _isPlaying;

      final playlistSource = ConcatenatingAudioSource(
        children: _tracks.map(_buildAudioSource).toList(),
      );
      await _audioPlayer.setAudioSource(playlistSource);
      
      if (currentIdx != -1 && currentIdx < _tracks.length) {
        // seek back to the same position
        await _audioPlayer.seek(currentPlayProgress, index: currentIdx);
        if (wasPlaying) {
          await _audioPlayer.play();
        }
      }
    }

    // Update matching file paths inside user custom playlists (_playlists)
    bool playlistChanged = false;
    for (int i = 0; i < _playlists.length; i++) {
      final p = _playlists[i];
      final pathIdx = p.trackPaths.indexOf(track.filePath);
      if (pathIdx != -1) {
        final updatedPaths = List<String>.from(p.trackPaths);
        updatedPaths[pathIdx] = newPath;
        _playlists[i] = p.copyWith(trackPaths: updatedPaths);
        playlistChanged = true;
      }
    }

    if (playlistChanged) {
      await _savePlaylists();
    }
  }

  Future<void> deleteTrack(Track track) async {
    final currentTrack = _currentIndex >= 0 && _currentIndex < _tracks.length ? _tracks[_currentIndex] : null;
    final isDeletingCurrent = currentTrack != null && currentTrack.filePath == track.filePath;
    
    final wasPlaying = _isPlaying;
    final currentPlayProgress = _progress;

    // 1. Stop playback if the current track is being deleted
    if (isDeletingCurrent) {
      await _audioPlayer.stop();
      _isPlaying = false;
      _currentIndex = -1;
    }

    // 2. Physically delete the file on disk
    final file = File(track.filePath);
    if (file.existsSync()) {
      try {
        await file.delete();
        debugPrint('File deleted from storage: ${track.filePath}');
      } catch (e) {
        debugPrint('Error deleting file: $e');
      }
    }

    // 3. Remove from _libraryTracks
    _libraryTracks.removeWhere((t) => t.filePath == track.filePath);

    // 4. Remove from active tracks queue
    _tracks.removeWhere((t) => t.filePath == track.filePath);

    // 5. Update matching file paths inside user custom playlists (_playlists)
    bool playlistChanged = false;
    for (int i = 0; i < _playlists.length; i++) {
      final p = _playlists[i];
      if (p.trackPaths.contains(track.filePath)) {
        final updatedPaths = List<String>.from(p.trackPaths);
        updatedPaths.remove(track.filePath);
        _playlists[i] = p.copyWith(trackPaths: updatedPaths);
        playlistChanged = true;
      }
    }
    if (playlistChanged) {
      await _savePlaylists();
    }

    // 6. Delete from download history in database if present
    try {
      final db = await StorageService().database;
      await db.delete(
        'youtube_downloads',
        where: 'filePath = ?',
        whereArgs: [track.filePath],
      );
    } catch (e) {
      debugPrint('Error deleting download entry: $e');
    }

    // 7. Re-initialize active playing source if we still have tracks
    if (_tracks.isNotEmpty) {
      final playlistSource = ConcatenatingAudioSource(
        children: _tracks.map(_buildAudioSource).toList(),
      );
      await _audioPlayer.setAudioSource(playlistSource);

      if (!isDeletingCurrent && currentTrack != null) {
        // Find the new index of the playing track
        final newIdx = _tracks.indexWhere((t) => t.filePath == currentTrack.filePath);
        if (newIdx != -1) {
          _currentIndex = newIdx;
          await _audioPlayer.seek(currentPlayProgress, index: newIdx);
          if (wasPlaying) {
            await _audioPlayer.play();
          }
        }
      }
    } else {
      _currentIndex = -1;
      _isPlaying = false;
    }

    notifyListeners();
  }

  AppThemeMode _appThemeMode = AppThemeMode.black;

  AppThemeMode get appThemeMode => _appThemeMode;

  Future<void> setAppThemeMode(AppThemeMode mode) async {
    _appThemeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_mode', mode.name);
  }

  Future<void> _loadAppThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMode = prefs.getString('app_theme_mode');
    if (savedMode != null) {
      final mode = AppThemeMode.values.firstWhere(
        (e) => e.name == savedMode,
        orElse: () => AppThemeMode.black,
      );
      _appThemeMode = mode;
      notifyListeners();
    }
  }

  // --- Speed Control & Continue Listening ---

  Future<void> setSpeed(double val) async {
    _speed = val;
    await _audioPlayer.setSpeed(val);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('playback_speed', val);
  }

  Future<void> _loadPlaybackSpeed() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSpeed = prefs.getDouble('playback_speed') ?? 1.0;
    _speed = savedSpeed;
    await _audioPlayer.setSpeed(savedSpeed);
    notifyListeners();
  }

  Future<void> _savePlaybackPosition() async {
    final track = currentTrack;
    if (track == null) return;

    final now = DateTime.now();
    // Throttle disk writes to once per 3 seconds
    if (now.difference(_lastPositionSaveTime) < const Duration(seconds: 3)) {
      return;
    }
    _lastPositionSaveTime = now;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_played_track_id', track.id);
      await prefs.setString('last_played_track_path', track.filePath);
      await prefs.setInt('last_played_position', _progress.inMilliseconds);
    } catch (e) {
      debugPrint('Error saving playback position: $e');
    }
  }

  Future<void> _loadLastPlayedTrack() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trackPath = prefs.getString('last_played_track_path');
      final posMs = prefs.getInt('last_played_position') ?? 0;

      if (trackPath != null && trackPath.isNotEmpty && File(trackPath).existsSync()) {
        final idx = _tracks.indexWhere((t) => t.filePath == trackPath);
        if (idx != -1) {
          _currentIndex = idx;
          _progress = Duration(milliseconds: posMs);
          await _audioPlayer.seek(_progress, index: _currentIndex);
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Error loading last played track: $e');
    }
  }
}

enum AppThemeMode {
  black,
  white,
  grey,
  beige,
}
