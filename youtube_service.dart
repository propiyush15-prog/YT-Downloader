import 'dart:io';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YouTubeVideoDetails {
  final Video video;
  final List<StreamOption> downloadOptions;

  YouTubeVideoDetails({
    required this.video,
    required this.downloadOptions,
  });
}

class StreamOption {
  final String label;
  final dynamic streamInfo; // Can be MuxedStreamInfo or AudioOnlyStreamInfo
  final String fileExtension;
  final String sizeLabel;

  StreamOption({
    required this.label,
    required this.streamInfo,
    required this.fileExtension,
    required this.sizeLabel,
  });
}

class YoutubeService {
  final YoutubeExplode _yt = YoutubeExplode();

  /// Parse video ID from url
  String? parseVideoId(String url) {
    return VideoId.parseVideoId(url);
  }

  /// Fetch video details and available download streams
  Future<YouTubeVideoDetails> fetchVideoDetails(String url) async {
    try {
      final videoId = parseVideoId(url);
      if (videoId == null) {
        throw Exception("Invalid YouTube URL");
      }

      // Fetch video metadata
      final video = await _yt.videos.get(videoId);

      // Fetch stream manifest
      final manifest = await _yt.videos.streams.getManifest(videoId);

      final List<StreamOption> options = [];

      // Add Muxed Streams (Video + Audio) - easiest to play directly
      for (final stream in manifest.muxed) {
        final label = "${stream.videoQuality.label} (Video + Audio)";
        final sizeMB = stream.size.totalMegaBytes;
        options.add(
          StreamOption(
            label: label,
            streamInfo: stream,
            fileExtension: 'mp4',
            sizeLabel: "${sizeMB.toStringAsFixed(1)} MB",
          ),
        );
      }

      // Add Audio-only Streams
      for (final stream in manifest.audioOnly) {
        final label = "Audio (${stream.bitrate.kilobitsPerSecond}kbps)";
        final sizeMB = stream.size.totalMegaBytes;
        options.add(
          StreamOption(
            label: label,
            streamInfo: stream,
            fileExtension: stream.container.name == 'mp4' ? 'm4a' : stream.container.name,
            sizeLabel: "${sizeMB.toStringAsFixed(1)} MB",
          ),
        );
      }

      // If no options, try to get video-only streams (fallback)
      if (options.isEmpty) {
        for (final stream in manifest.videoOnly) {
          final label = "${stream.videoQuality.label} (Video Only)";
          final sizeMB = stream.size.totalMegaBytes;
          options.add(
            StreamOption(
              label: label,
              streamInfo: stream,
              fileExtension: 'mp4',
              sizeLabel: "${sizeMB.toStringAsFixed(1)} MB",
            ),
          );
        }
      }

      // Sort options so highest quality video is first
      options.sort((a, b) {
        if (a.label.contains("Audio") && !b.label.contains("Audio")) {
          return 1; // Put audios below video
        }
        if (!a.label.contains("Audio") && b.label.contains("Audio")) {
          return -1;
        }
        return b.sizeLabel.compareTo(a.sizeLabel); // Sort by size as a fallback proxy
      });

      return YouTubeVideoDetails(
        video: video,
        downloadOptions: options,
      );
    } catch (e) {
      throw Exception("Failed to load video info: ${e.toString()}");
    }
  }

  /// Download a YouTube stream directly to a file while posting progress, speed, and time estimations
  Future<void> downloadStream({
    required StreamOption option,
    required String savedPath,
    required Function(double progress, String speed, String remainingTime) onProgress,
  }) async {
    IOSink? fileStream;
    try {
      final streamInfo = option.streamInfo;
      final responseStream = _yt.videos.streams.get(streamInfo);
      
      final file = File(savedPath);
      
      // Ensure parent directories exist
      final directory = file.parent;
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }

      fileStream = file.openWrite();
      
      int bytesWritten = 0;
      final totalBytes = streamInfo.size.totalBytes;
      
      final stopwatch = Stopwatch()..start();
      
      await for (final data in responseStream) {
        fileStream.add(data);
        bytesWritten += data.length;
        
        final progress = totalBytes > 0 ? (bytesWritten / totalBytes) : 0.0;
        
        // Speed calculation
        final elapsedSeconds = stopwatch.elapsedMilliseconds / 1000.0;
        final speedBytesPerSecond = elapsedSeconds > 0 ? (bytesWritten / elapsedSeconds) : 0.0;
        
        final speedMB = speedBytesPerSecond / (1024 * 1024);
        final speedLabel = speedMB >= 1.0 
            ? "${speedMB.toStringAsFixed(1)} MB/s" 
            : "${(speedBytesPerSecond / 1024).toStringAsFixed(0)} KB/s";
            
        // Remaining time estimation
        final remainingBytes = totalBytes - bytesWritten;
        final remainingSeconds = speedBytesPerSecond > 0 ? (remainingBytes / speedBytesPerSecond).round() : 0;
        
        String remainingTimeLabel;
        if (remainingSeconds < 0) {
          remainingTimeLabel = "--:--";
        } else if (remainingSeconds > 3600) {
          final hours = remainingSeconds ~/ 3600;
          final minutes = (remainingSeconds % 3600) ~/ 60;
          final seconds = remainingSeconds % 60;
          remainingTimeLabel = "${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
        } else {
          final minutes = remainingSeconds ~/ 60;
          final seconds = remainingSeconds % 60;
          remainingTimeLabel = "${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
        }
        
        onProgress(
          progress.clamp(0.0, 1.0),
          speedLabel,
          remainingTimeLabel,
        );
      }
      
      await fileStream.flush();
      await fileStream.close();
      stopwatch.stop();
    } catch (e) {
      if (fileStream != null) {
        try {
          await fileStream.close();
        } catch (_) {}
      }
      throw Exception("Download error: ${e.toString()}");
    }
  }

  void close() {
    _yt.close();
  }
}
