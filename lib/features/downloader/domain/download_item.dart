
enum DownloadStatus {
  pending,
  downloading,
  paused,
  completed,
  failed,
  cancelled,
}

class DownloadItem {
  final String id;
  final String url;
  final String title;
  final String reciter;
  final int durationSeconds; // duration in seconds
  final String thumbnailUrl;
  final double progress; // 0.0 to 1.0
  final DownloadStatus status;
  final String? filePath;
  final String? error;
  final DateTime downloadDate;

  DownloadItem({
    required this.id,
    required this.url,
    required this.title,
    required this.reciter,
    required this.durationSeconds,
    required this.thumbnailUrl,
    this.progress = 0.0,
    this.status = DownloadStatus.pending,
    this.filePath,
    this.error,
    required this.downloadDate,
  });

  DownloadItem copyWith({
    String? id,
    String? url,
    String? title,
    String? reciter,
    int? durationSeconds,
    String? thumbnailUrl,
    double? progress,
    DownloadStatus? status,
    String? filePath,
    String? error,
    DateTime? downloadDate,
  }) {
    return DownloadItem(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      reciter: reciter ?? this.reciter,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      filePath: filePath ?? this.filePath,
      error: error ?? this.error,
      downloadDate: downloadDate ?? this.downloadDate,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'url': url,
      'title': title,
      'reciter': reciter,
      'durationSeconds': durationSeconds,
      'thumbnailUrl': thumbnailUrl,
      'progress': progress,
      'status': status.name,
      'filePath': filePath,
      'error': error,
      'downloadDate': downloadDate.toIso8601String(),
    };
  }

  factory DownloadItem.fromJson(Map<String, dynamic> map) {
    return DownloadItem(
      id: map['id'] as String,
      url: map['url'] as String,
      title: map['title'] as String,
      reciter: map['reciter'] as String,
      durationSeconds: map['durationSeconds'] as int,
      thumbnailUrl: map['thumbnailUrl'] as String,
      progress: (map['progress'] as num).toDouble(),
      status: DownloadStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => DownloadStatus.pending,
      ),
      filePath: map['filePath'] as String?,
      error: map['error'] as String?,
      downloadDate: DateTime.parse(map['downloadDate'] as String),
    );
  }
}
