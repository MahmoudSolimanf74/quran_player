import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../domain/download_item.dart';
import 'storage_service.dart';
import 'youtube_service.dart';
import 'yt_dlp_bridge.dart';

/// Native Android yt-dlp download service.
/// Downloads audio as-is (m4a/webm) from YouTube using yt-dlp via YtDlpBridge.
/// No FFmpeg, no conversion — just_audio plays m4a/webm natively on Android.
class DownloadService extends ChangeNotifier {
  static final DownloadService _instance = DownloadService._internal();
  factory DownloadService() => _instance;
  DownloadService._internal();

  final StorageService _storageService = StorageService();
  final YoutubeService _youtubeService = YoutubeService();

  List<DownloadItem> _queue = [];
  List<DownloadItem> _history = [];

  List<DownloadItem> get queue => _queue;
  List<DownloadItem> get history => _history;

  bool _isInitialized = false;
  bool _isDownloading = false;
  VoidCallback? _onLibraryRefresh;

  StreamSubscription<YtDlpEvent>? _eventSubscription;
  final Map<String, String> _downloadSpeeds = {};
  final Map<String, String> _downloadEtas = {};
  final Map<String, double> _lastSavedProgress = {};

  String getDownloadSpeed(String id) => _downloadSpeeds[id] ?? '';
  String getDownloadEta(String id) => _downloadEtas[id] ?? '';

  void init({VoidCallback? onLibraryRefresh}) {
    if (_isInitialized) return;
    _onLibraryRefresh = onLibraryRefresh;
    _loadFromDatabase();
    _isInitialized = true;
  }

  Future<void> _loadFromDatabase() async {
    _queue = await _storageService.getQueue();
    _history = await _storageService.getHistory();
    notifyListeners();

    // 1. Initialize native yt-dlp first
    final isInit = await YtDlpBridge.init();
    debugPrint('[DownloadService] Native yt-dlp initialized: $isInit');

    // 2. Start listening to events from the bridge
    _listenToYtDlpEvents();

    // On startup, reset downloading/pending → paused, and heal any videoplayback URLs
    bool changed = false;
    for (int i = 0; i < _queue.length; i++) {
      final s = _queue[i].status;
      var item = _queue[i];
      bool itemChanged = false;

      if (item.url.contains('videoplayback')) {
        item = item.copyWith(url: 'https://www.youtube.com/watch?v=${item.id}');
        itemChanged = true;
      }

      if (s == DownloadStatus.downloading || s == DownloadStatus.pending) {
        item = item.copyWith(status: DownloadStatus.paused);
        itemChanged = true;
      }

      if (itemChanged) {
        _queue[i] = item;
        await _storageService.saveDownload(item);
        changed = true;
      }
    }

    // Also heal videoplayback URLs in history
    for (int i = 0; i < _history.length; i++) {
      final item = _history[i];
      if (item.url.contains('videoplayback')) {
        final healedItem = item.copyWith(url: 'https://www.youtube.com/watch?v=${item.id}');
        _history[i] = healedItem;
        await _storageService.saveDownload(healedItem);
        changed = true;
      }
    }

    if (changed) notifyListeners();

    _processQueue();
  }

  // ──────────────────────────────────────────────────────────────
  // Native Event Handlers
  // ──────────────────────────────────────────────────────────────

  void _listenToYtDlpEvents() {
    _eventSubscription?.cancel();
    _eventSubscription = YtDlpBridge.events.listen(
      (event) {
        if (event is YtDlpProgressEvent) {
          _handleProgressEvent(event);
        } else if (event is YtDlpCompletedEvent) {
          _handleCompletedEvent(event);
        } else if (event is YtDlpErrorEvent) {
          _handleErrorEvent(event);
        }
      },
      onError: (err) {
        debugPrint('[DownloadService] Stream error: $err');
      },
    );
  }

  void _handleProgressEvent(YtDlpProgressEvent event) async {
    _downloadSpeeds[event.videoId] = event.speed;
    
    if (event.eta > 0) {
      final mins = event.eta ~/ 60;
      final secs = event.eta % 60;
      _downloadEtas[event.videoId] = mins > 0 ? '$mins د و $secs ث' : '$secs ثانية';
    } else {
      _downloadEtas[event.videoId] = '';
    }

    _updateQueueItem(event.videoId, progress: event.progress, status: DownloadStatus.downloading);
    notifyListeners();

    // Throttle database updates for progress to prevent slow-down
    final lastProgress = _lastSavedProgress[event.videoId] ?? 0.0;
    if ((event.progress - lastProgress).abs() > 0.10 || event.progress >= 0.99) {
      _lastSavedProgress[event.videoId] = event.progress;
      await _storageService.updateDownloadStatus(
        event.videoId,
        DownloadStatus.downloading,
        progress: event.progress,
      );
    }
  }

  void _handleCompletedEvent(YtDlpCompletedEvent event) async {
    _downloadSpeeds.remove(event.videoId);
    _downloadEtas.remove(event.videoId);
    _lastSavedProgress.remove(event.videoId);

    final qItem = _getItem(event.videoId);
    if (qItem == null) return;

    final completedItem = qItem.copyWith(
      status: DownloadStatus.completed,
      progress: 1.0,
      filePath: event.filePath,
    );

    _queue.removeWhere((t) => t.id == event.videoId);
    _history.removeWhere((t) => t.id == event.videoId);
    _history.insert(0, completedItem);

    await _storageService.saveDownload(completedItem);
    notifyListeners();

    _onLibraryRefresh?.call();

    _isDownloading = false;
    _processQueue();
  }

  void _handleErrorEvent(YtDlpErrorEvent event) async {
    _downloadSpeeds.remove(event.videoId);
    _downloadEtas.remove(event.videoId);
    _lastSavedProgress.remove(event.videoId);

    // If cancellation was requested, it normally returns as error event
    if (event.error.contains('إلغاء') || event.error.toLowerCase().contains('cancel')) {
      return;
    }

    _markFailed(event.videoId, event.error);

    _isDownloading = false;
    _processQueue();
  }

  // ──────────────────────────────────────────────────────────────
  // Queue Processor
  // ──────────────────────────────────────────────────────────────

  Future<void> _processQueue() async {
    if (_isDownloading) return;

    final idx =
        _queue.indexWhere((item) => item.status == DownloadStatus.pending);
    if (idx == -1) {
      _isDownloading = false;
      return;
    }

    _isDownloading = true;
    var item = _queue[idx];

    // Heal URL on-the-fly if it contains expired videoplayback parameters
    if (item.url.contains('videoplayback')) {
      item = item.copyWith(url: 'https://www.youtube.com/watch?v=${item.id}');
      _queue[idx] = item;
      await _storageService.saveDownload(item);
    }

    try {
      final downloadDir = item.filePath ?? await _storageService.getYoutubeDownloadDirectory();

      final success = await YtDlpBridge.startDownload(
        videoId: item.id,
        url: item.url,
        saveDir: downloadDir,
        title: item.title,
      );

      if (!success) {
        throw Exception('فشل بدء خدمة التنزيل');
      }

      _updateQueueItem(item.id, status: DownloadStatus.downloading, progress: 0.0);
      await _storageService.updateDownloadStatus(
        item.id,
        DownloadStatus.downloading,
        progress: 0.0,
      );
      notifyListeners();

    } catch (e) {
      debugPrint('[DownloadService] Error in _processQueue: $e');
      _markFailed(item.id, e.toString());
      _isDownloading = false;
      _processQueue();
    }
  }

  // ──────────────────────────────────────────────────────────────
  // Helpers
  // ──────────────────────────────────────────────────────────────

  DownloadItem? _getItem(String id) {
    final idx = _queue.indexWhere((t) => t.id == id);
    return idx != -1 ? _queue[idx] : null;
  }

  void _updateQueueItem(String id,
      {DownloadStatus? status, double? progress}) {
    final idx = _queue.indexWhere((t) => t.id == id);
    if (idx != -1) {
      _queue[idx] = _queue[idx].copyWith(status: status, progress: progress);
    }
  }

  void _markFailed(String id, String error) {
    final idx = _queue.indexWhere((t) => t.id == id);
    if (idx != -1) {
      final failed = _queue[idx].copyWith(
        status: DownloadStatus.failed,
        error: error.replaceAll('Exception:', '').trim(),
      );
      _queue.removeAt(idx);
      _history.removeWhere((t) => t.id == id);
      _history.insert(0, failed);
      _storageService.saveDownload(failed);
      notifyListeners();
    }
  }

  // ──────────────────────────────────────────────────────────────
  // Public API
  // ──────────────────────────────────────────────────────────────

  Future<DownloadItem?> fetchVideoInfo(String url) async {
    try {
      final meta = await YtDlpBridge.fetchMetadata(url);
      final duration = meta['duration'] as int? ?? 0;
      return DownloadItem(
        id: meta['id'] as String? ?? '',
        url: url.trim(),
        title: meta['title'] as String? ?? 'تلاوة قرآنية',
        reciter: meta['uploader'] as String? ?? 'قارئ غير معروف',
        durationSeconds: duration,
        thumbnailUrl: meta['thumbnail'] as String? ?? '',
        downloadDate: DateTime.now(),
      );
    } catch (e) {
      debugPrint('fetchVideoInfo via yt-dlp failed, falling back to pure dart: $e');
      return await _youtubeService.fetchMetadata(url);
    }
  }

  Future<void> startDownload(DownloadItem item, String downloadDir) async {
    if (_queue.any((t) => t.id == item.id)) return;

    var finalItem = item;
    if (finalItem.url.contains('videoplayback')) {
      finalItem = finalItem.copyWith(url: 'https://www.youtube.com/watch?v=${finalItem.id}');
    }

    final newItem =
        finalItem.copyWith(status: DownloadStatus.pending, progress: 0.0, filePath: downloadDir);
    _queue.add(newItem);
    await _storageService.saveDownload(newItem);
    notifyListeners();

    _processQueue();
  }

  Future<void> pauseDownload(String id) async {
    final idx = _queue.indexWhere((t) => t.id == id);
    if (idx == -1) return;

    final item = _queue[idx];
    if (item.status == DownloadStatus.downloading) {
      await YtDlpBridge.cancelDownload(id);
    }

    _queue[idx] = _queue[idx].copyWith(status: DownloadStatus.paused);
    await _storageService.updateDownloadStatus(id, DownloadStatus.paused);
    notifyListeners();

    if (_isDownloading) {
      _isDownloading = false;
      _processQueue();
    }
  }

  Future<void> resumeDownload(String id, String downloadDir) async {
    final idx = _queue.indexWhere((t) => t.id == id);
    if (idx == -1) return;

    var item = _queue[idx];
    if (item.url.contains('videoplayback')) {
      item = item.copyWith(url: 'https://www.youtube.com/watch?v=${item.id}');
    }

    _queue[idx] = item.copyWith(status: DownloadStatus.pending, filePath: downloadDir);
    await _storageService.saveDownload(_queue[idx]);
    notifyListeners();
    _processQueue();
  }

  Future<void> cancelDownload(String id) async {
    final idx = _queue.indexWhere((t) => t.id == id);
    if (idx != -1) {
      final item = _queue[idx];
      if (item.status == DownloadStatus.downloading) {
        await YtDlpBridge.cancelDownload(id);
      }

      _queue.removeAt(idx);
      await _storageService.deleteDownload(id);
      notifyListeners();
    }

    if (_isDownloading) {
      _isDownloading = false;
      _processQueue();
    }
  }

  Future<void> retryDownload(String id, String downloadDir) async {
    final idx = _history.indexWhere((t) => t.id == id);
    if (idx == -1) return;

    var item = _history[idx];
    _history.removeAt(idx);

    if (item.url.contains('videoplayback')) {
      item = item.copyWith(url: 'https://www.youtube.com/watch?v=${item.id}');
    }

    final newItem =
        item.copyWith(status: DownloadStatus.pending, progress: 0.0, error: null, filePath: downloadDir);
    _queue.add(newItem);
    await _storageService.saveDownload(newItem);
    notifyListeners();

    _processQueue();
  }

  Future<void> clearHistory() async {
    _history.clear();
    await _storageService.clearHistory();
    notifyListeners();
  }

  Future<void> deleteHistoryItem(String id) async {
    final idx = _history.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _history.removeAt(idx);
    await _storageService.deleteDownload(id);
    notifyListeners();
  }

  Future<bool> updateDownloader() async {
    try {
      final result = await YtDlpBridge.update();
      debugPrint('yt-dlp update status: $result');
      return result == 'DONE' || result == 'ALREADY_UP_TO_DATE';
    } catch (_) {
      return false;
    }
  }

  Future<String> getDownloaderVersion() async {
    try {
      final isInit = await YtDlpBridge.isInitialized();
      return isInit ? 'yt-dlp (Native Engine)' : 'yt-dlp (غير نشط)';
    } catch (_) {
      return 'yt-dlp';
    }
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    _youtubeService.close();
    super.dispose();
  }
}
