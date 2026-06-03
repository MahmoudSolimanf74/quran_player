import 'dart:async';
import 'package:flutter/services.dart';

abstract class YtDlpEvent {
  final String videoId;
  YtDlpEvent(this.videoId);
}

class YtDlpProgressEvent extends YtDlpEvent {
  final double progress; // 0.0 - 1.0
  final int eta; // in seconds
  final String speed; // formatted speed string (e.g. "1.23 MiB/s")

  YtDlpProgressEvent(String videoId, this.progress, this.eta, this.speed) : super(videoId);
}

class YtDlpCompletedEvent extends YtDlpEvent {
  final String filePath;

  YtDlpCompletedEvent(String videoId, this.filePath) : super(videoId);
}

class YtDlpErrorEvent extends YtDlpEvent {
  final String error;

  YtDlpErrorEvent(String videoId, this.error) : super(videoId);
}

class YtDlpBridge {
  static const MethodChannel _coreChannel = MethodChannel('com.example.quran_player/ytdl_core');
  static const EventChannel _eventChannel = EventChannel('com.example.quran_player/ytdl_events');

  static Stream<YtDlpEvent>? _eventStream;

  /// Initializes yt-dlp library inside Android
  static Future<bool> init() async {
    try {
      final bool? success = await _coreChannel.invokeMethod<bool>('initYtDlp');
      return success ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  /// Checks if yt-dlp library is initialized
  static Future<bool> isInitialized() async {
    try {
      final bool? result = await _coreChannel.invokeMethod<bool>('isYtDlpInitialized');
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  /// Triggers a dynamic update for yt-dlp binary from official GitHub releases.
  /// Returns the status string (e.g. "DONE", "ALREADY_UP_TO_DATE", or error string).
  static Future<String> update() async {
    try {
      final String? status = await _coreChannel.invokeMethod<String>('updateYtDlp');
      return status ?? 'UNKNOWN';
    } on PlatformException catch (e) {
      return 'ERROR: ${e.message}';
    }
  }

  /// Extracts metadata for a video URL directly using local yt-dlp
  static Future<Map<String, dynamic>> fetchMetadata(String url) async {
    try {
      final Map<dynamic, dynamic>? meta = await _coreChannel.invokeMapMethod<dynamic, dynamic>(
        'fetchMetadata',
        {'url': url},
      );
      if (meta == null) throw Exception('فشل استخراج البيانات');
      return Map<String, dynamic>.from(meta);
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'فشل استخراج البيانات');
    }
  }

  /// Starts downloading the video in the native background Foreground Service
  static Future<bool> startDownload({
    required String videoId,
    required String url,
    required String saveDir,
    required String title,
  }) async {
    try {
      final bool? success = await _coreChannel.invokeMethod<bool>('startDownload', {
        'videoId': videoId,
        'url': url,
        'saveDir': saveDir,
        'title': title,
      });
      return success ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  /// Cancels an active download task
  static Future<bool> cancelDownload(String videoId) async {
    try {
      final bool? success = await _coreChannel.invokeMethod<bool>('cancelDownload', {
        'videoId': videoId,
      });
      return success ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  /// Listens to real-time events from the native background downloader service
  static Stream<YtDlpEvent> get events {
    _eventStream ??= _eventChannel.receiveBroadcastStream().map((dynamic event) {
      final map = Map<String, dynamic>.from(event as Map);
      final type = map['type'] as String;
      final videoId = map['videoId'] as String;

      switch (type) {
        case 'progress':
          final progress = (map['progress'] as num).toDouble();
          final eta = (map['eta'] as num).toInt();
          final speed = map['speed'] as String;
          return YtDlpProgressEvent(videoId, progress, eta, speed);
        case 'completed':
          final filePath = map['filePath'] as String;
          return YtDlpCompletedEvent(videoId, filePath);
        case 'error':
          final error = map['error'] as String;
          return YtDlpErrorEvent(videoId, error);
        default:
          throw Exception('Unknown event type: $type');
      }
    });
    return _eventStream!;
  }
}
