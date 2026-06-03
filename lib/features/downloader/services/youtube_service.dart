import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import '../domain/download_item.dart';

/// Handles all YouTube interactions using youtube_explode_dart (pure Dart, no native binaries).
class YoutubeService {
  final yt.YoutubeExplode _yt = yt.YoutubeExplode();

  void close() => _yt.close();

  // ──────────────────────────────────────────────────────────
  // Video ID parsing
  // ──────────────────────────────────────────────────────────

  String? parseVideoId(String url) {
    try {
      final videoId = yt.VideoId.parseVideoId(url);
      return videoId;
    } catch (_) {
      return null;
    }
  }

  // ──────────────────────────────────────────────────────────
  // Metadata extraction
  // ──────────────────────────────────────────────────────────

  Future<DownloadItem> fetchMetadata(String url) async {
    final videoId = parseVideoId(url.trim());
    if (videoId == null) throw Exception('رابط يوتيوب غير صالح');

    try {
      final video = await _yt.videos.get(videoId);

      final thumbnail = video.thumbnails.highResUrl.isNotEmpty
          ? video.thumbnails.highResUrl
          : 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';

      return DownloadItem(
        id: videoId,
        url: url.trim(),
        title: video.title.trim(),
        reciter: _detectReciter(video.title, video.author),
        durationSeconds: video.duration?.inSeconds ?? 0,
        thumbnailUrl: thumbnail,
        downloadDate: DateTime.now(),
      );
    } catch (e) {
      debugPrint('youtube_explode metadata fetch failed: $e');
      throw Exception(
          'فشل استخراج بيانات الرابط: ${e.toString().replaceAll('Exception:', '').trim()}');
    }
  }

  // ──────────────────────────────────────────────────────────
  // Best audio stream info
  // ──────────────────────────────────────────────────────────

  Future<yt.AudioOnlyStreamInfo> getHighestBitrateAudioStream(
      String videoId) async {
    final manifest = await _yt.videos.streamsClient.getManifest(videoId);
    final streams = manifest.audioOnly;
    if (streams.isEmpty) {
      throw Exception('لا يوجد مسار صوتي متاح لهذا المقطع');
    }
    return streams.withHighestBitrate();
  }

  /// Returns a byte stream for the given stream info.
  /// Uses youtube_explode's own client which handles required headers → no 403.
  Stream<List<int>> getAudioByteStream(yt.AudioOnlyStreamInfo streamInfo) {
    return _yt.videos.streamsClient.get(streamInfo);
  }

  // ──────────────────────────────────────────────────────────
  // Helpers
  // ──────────────────────────────────────────────────────────

  String _detectReciter(String title, String author) {
    final titleMatch = RegExp(
      r'(الشيخ|القارئ|بصوت)\s+([^\d\s\-\|]+(?:\s+[^\d\s\-\|]+){1,3})',
    ).firstMatch(title);
    if (titleMatch != null) return titleMatch.group(2)!.trim();
    if (author.isNotEmpty && author.length < 40) return author;
    return 'قارئ غير معروف';
  }
}
