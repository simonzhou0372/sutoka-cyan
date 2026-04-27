import 'media_type.dart';

enum DownloadStatus { queued, downloading, completed, failed }

class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.title,
    required this.type,
    required this.progress,
    required this.status,
    required this.path,
    required this.sourceId,
    this.remoteUrl,
  });

  final String id;
  final String title;
  final MediaType type;
  final double progress;
  final DownloadStatus status;
  final String path;
  final String sourceId;
  final String? remoteUrl;

  String get statusLabel {
    switch (status) {
      case DownloadStatus.queued:
        return '排队中';
      case DownloadStatus.downloading:
        return '下载中';
      case DownloadStatus.completed:
        return '已完成';
      case DownloadStatus.failed:
        return '失败';
    }
  }

  DownloadTask copyWith({
    String? id,
    String? title,
    MediaType? type,
    double? progress,
    DownloadStatus? status,
    String? path,
    String? sourceId,
    String? remoteUrl,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      path: path ?? this.path,
      sourceId: sourceId ?? this.sourceId,
      remoteUrl: remoteUrl ?? this.remoteUrl,
    );
  }
}
