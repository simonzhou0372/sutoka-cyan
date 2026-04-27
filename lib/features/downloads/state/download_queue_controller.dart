import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/download_task.dart';
import '../../../shared/models/media_item.dart';
import '../../../shared/models/media_type.dart';
import '../../../shared/models/source_runtime_models.dart';

class DownloadQueueController extends StateNotifier<List<DownloadTask>> {
  DownloadQueueController([List<DownloadTask> initial = const []]) : super(initial);

  void enqueueFromMediaItem(MediaItem item, {String savePath = 'D:/Sutoka/Downloads'}) {
    state = [
      DownloadTask(
        id: 'task_${DateTime.now().microsecondsSinceEpoch}',
        title: item.title,
        type: item.type,
        progress: 0,
        status: DownloadStatus.queued,
        path: savePath,
        sourceId: item.sourceName,
      ),
      ...state,
    ];
  }

  void enqueueResolvedLink({
    required String title,
    required String sourceId,
    required String savePath,
    required SourceResolvedLink link,
  }) {
    state = [
      DownloadTask(
        id: 'task_${DateTime.now().microsecondsSinceEpoch}',
        title: '$title · ${link.label}',
        type: MediaType.image,
        progress: 0,
        status: DownloadStatus.queued,
        path: savePath,
        sourceId: sourceId,
        remoteUrl: link.url,
      ),
      ...state,
    ];
  }

  void updateProgress(String taskId, double progress, DownloadStatus status) {
    state = [
      for (final task in state)
        if (task.id == taskId)
          task.copyWith(progress: progress, status: status)
        else
          task,
    ];
  }

  void removeTask(String taskId) {
    state = state.where((task) => task.id != taskId).toList();
  }
}
