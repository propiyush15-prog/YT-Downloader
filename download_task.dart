enum DownloadStatus {
  waiting,
  downloading,
  completed,
  failed,
}

class DownloadTask {
  final String id;
  final String videoId;
  final String title;
  final String thumbnailUrl;
  final String author;
  final String quality;
  final String savedPath;

  DownloadStatus status;
  double progress; // Between 0.0 and 1.0
  String speed; // e.g. "4.5 MB/s"
  String remainingTime; // e.g. "00:25"
  String? error;

  DownloadTask({
    required this.id,
    required this.videoId,
    required this.title,
    required this.thumbnailUrl,
    required this.author,
    required this.quality,
    required this.savedPath,
    this.status = DownloadStatus.waiting,
    this.progress = 0.0,
    this.speed = "0 KB/s",
    this.remainingTime = "--:--",
    this.error,
  });

  // Helper to clone a task with updated attributes
  DownloadTask copyWith({
    DownloadStatus? status,
    double? progress,
    String? speed,
    String? remainingTime,
    String? error,
  }) {
    return DownloadTask(
      id: id,
      videoId: videoId,
      title: title,
      thumbnailUrl: thumbnailUrl,
      author: author,
      quality: quality,
      savedPath: savedPath,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      speed: speed ?? this.speed,
      remainingTime: remainingTime ?? this.remainingTime,
      error: error ?? this.error,
    );
  }
}
