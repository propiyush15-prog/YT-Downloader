import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../models/download_task.dart';
import '../services/youtube_service.dart';

enum SearchStatus {
  idle,
  searching,
  success,
  error,
}

class DownloadProvider extends ChangeNotifier {
  final YoutubeService _ytService = YoutubeService();

  SearchStatus _searchStatus = SearchStatus.idle;
  String? _searchError;
  YouTubeVideoDetails? _currentVideoDetails;
  StreamOption? _selectedOption;

  final List<DownloadTask> _queue = [];

  // Getters
  SearchStatus get searchStatus => _searchStatus;
  String? get searchError => _searchError;
  YouTubeVideoDetails? get currentVideoDetails => _currentVideoDetails;
  StreamOption? get selectedOption => _selectedOption;
  List<DownloadTask> get queue => _queue;

  set selectedOption(StreamOption? option) {
    _selectedOption = option;
    notifyListeners();
  }

  /// Resolve user's desktop path safely on Windows, macOS, or Linux
  String getDesktopPath() {
    try {
      final home = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
      if (home != null) {
        final desktopDir = Directory(p.join(home, 'Desktop'));
        return desktopDir.path;
      }
    } catch (_) {}
    return Directory.current.path; // Fallback
  }

  /// Sanitize title to make it a safe Windows filename
  String _sanitizeFilename(String title) {
    // Replace characters that are forbidden in Windows file systems: < > : " / \ | ? *
    final sanitized = title.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
    // Trim length to avoid MAX_PATH restrictions (keep it under 100 characters)
    if (sanitized.length > 100) {
      return sanitized.substring(0, 100);
    }
    return sanitized.isEmpty ? "youtube_video" : sanitized;
  }

  /// Fetch video info from the input YouTube URL
  Future<void> fetchVideo(String url) async {
    if (url.trim().isEmpty) {
      _searchStatus = SearchStatus.error;
      _searchError = "Please enter a YouTube video URL.";
      notifyListeners();
      return;
    }

    _searchStatus = SearchStatus.searching;
    _searchError = null;
    _currentVideoDetails = null;
    _selectedOption = null;
    notifyListeners();

    try {
      final details = await _ytService.fetchVideoDetails(url);
      _currentVideoDetails = details;
      _searchStatus = SearchStatus.success;
      
      // Default select the first stream option
      if (details.downloadOptions.isNotEmpty) {
        _selectedOption = details.downloadOptions.first;
      }
      notifyListeners();
    } catch (e) {
      _searchStatus = SearchStatus.error;
      _searchError = e.toString().replaceAll("Exception:", "").trim();
      notifyListeners();
    }
  }

  /// Queue a new download task and run in background
  Future<void> startDownload() async {
    final details = _currentVideoDetails;
    final option = _selectedOption;

    if (details == null || option == null) {
      return;
    }

    final videoId = details.video.id.value;
    final title = details.video.title;
    final author = details.video.author;
    final thumbnailUrl = details.video.thumbnails.mediumResUrl;
    final qualityLabel = option.label;

    // Create unique ID for this download (allows downloading same video in different qualities)
    final taskId = "${videoId}_${qualityLabel.replaceAll(' ', '_')}";

    // Check if already in queue and not finished
    final existingTaskIndex = _queue.indexWhere((task) => task.id == taskId);
    if (existingTaskIndex != -1) {
      final existingTask = _queue[existingTaskIndex];
      if (existingTask.status == DownloadStatus.downloading || existingTask.status == DownloadStatus.waiting) {
        // Already downloading or waiting, do not add again
        return;
      }
      // If it failed or finished, remove it to allow re-downloading
      _queue.removeAt(existingTaskIndex);
    }

    // Determine filename
    final safeTitle = _sanitizeFilename(title);
    final desktopPath = getDesktopPath();
    
    // Create unique filename if file already exists
    String savedPath = p.join(desktopPath, "$safeTitle.${option.fileExtension}");
    int counter = 1;
    while (await File(savedPath).exists()) {
      savedPath = p.join(desktopPath, "${safeTitle}_($counter).${option.fileExtension}");
      counter++;
    }

    final task = DownloadTask(
      id: taskId,
      videoId: videoId,
      title: title,
      thumbnailUrl: thumbnailUrl,
      author: author,
      quality: qualityLabel,
      savedPath: savedPath,
      status: DownloadStatus.waiting,
    );

    _queue.insert(0, task); // Prepend to show newest at top of list
    notifyListeners();

    // Trigger the download in background asynchronously
    _runDownloadTask(task, option);
  }

  /// Download runner that mutates a task's state in-place and notifies listeners
  Future<void> _runDownloadTask(DownloadTask task, StreamOption option) async {
    final index = _queue.indexWhere((t) => t.id == task.id);
    if (index == -1) return;

    _queue[index].status = DownloadStatus.downloading;
    notifyListeners();

    try {
      await _ytService.downloadStream(
        option: option,
        savedPath: task.savedPath,
        onProgress: (progress, speed, remainingTime) {
          final idx = _queue.indexWhere((t) => t.id == task.id);
          if (idx != -1) {
            _queue[idx].progress = progress;
            _queue[idx].speed = speed;
            _queue[idx].remainingTime = remainingTime;
            notifyListeners();
          }
        },
      );

      final idx = _queue.indexWhere((t) => t.id == task.id);
      if (idx != -1) {
        _queue[idx].status = DownloadStatus.completed;
        _queue[idx].progress = 1.0;
        _queue[idx].speed = "Finished";
        _queue[idx].remainingTime = "00:00";
        notifyListeners();
      }
    } catch (e) {
      final idx = _queue.indexWhere((t) => t.id == task.id);
      if (idx != -1) {
        _queue[idx].status = DownloadStatus.failed;
        _queue[idx].error = e.toString().replaceAll("Exception:", "").trim();
        _queue[idx].speed = "Error";
        _queue[idx].remainingTime = "--:--";
        notifyListeners();
      }
    }
  }

  /// Remove a completed or failed task from the queue
  void removeTask(String taskId) {
    _queue.removeWhere((t) => t.id == taskId);
    notifyListeners();
  }

  /// Clear all completed or failed tasks from the queue
  void clearFinishedTasks() {
    _queue.removeWhere((t) => t.status == DownloadStatus.completed || t.status == DownloadStatus.failed);
    notifyListeners();
  }

  /// Reset current search preview
  void clearSearch() {
    _currentVideoDetails = null;
    _searchStatus = SearchStatus.idle;
    _searchError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _ytService.close();
    super.dispose();
  }
}
