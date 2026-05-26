import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/download_provider.dart';
import '../services/youtube_service.dart';
import 'toast_notification.dart';

class VideoPreviewCard extends StatelessWidget {
  const VideoPreviewCard({super.key});

  /// Format video duration to MM:SS or HH:MM:SS
  String _formatDuration(Duration? duration) {
    if (duration == null) return "0:00";
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;

    if (hours > 0) {
      return "$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}";
    }
    return "$minutes:${seconds.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = Provider.of<DownloadProvider>(context);
    final details = provider.currentVideoDetails;

    if (details == null) {
      return const SizedBox.shrink(); // Hide if nothing searched
    }

    final video = details.video;
    final durationLabel = _formatDuration(video.duration);

    return AnimatedOpacity(
      opacity: details != null ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 400),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 650;
              
              final content = [
                // 1. Thumbnail section with duration badge
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Container(
                          width: isWide ? 280 : double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.black12,
                            image: DecorationImage(
                              image: NetworkImage(video.thumbnails.highResUrl),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white12, width: 1),
                        ),
                        child: Text(
                          durationLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                
                if (isWide) const SizedBox(width: 28) else const SizedBox(height: 24),
                
                // 2. Details section
                Expanded(
                  flex: isWide ? 1 : 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Video title
                      Text(
                        video.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          height: 1.3,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // Channel info row
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.account_circle_outlined,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              video.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      // Dropdown & Action buttons
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Dropdown selector
                          Expanded(
                            child: DropdownButtonFormField<StreamOption>(
                              value: provider.selectedOption,
                              isExpanded: true,
                              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                              decoration: InputDecoration(
                                labelText: "Choose Quality / Format",
                                labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                fillColor: theme.brightness == Brightness.dark 
                                    ? const Color(0xFF0F172A) 
                                    : const Color(0xFFF1F5F9),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              ),
                              items: details.downloadOptions.map((option) {
                                return DropdownMenuItem<StreamOption>(
                                  value: option,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.between,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          option.label,
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        option.sizeLabel,
                                        style: TextStyle(
                                          color: theme.colorScheme.primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (option) {
                                provider.selectedOption = option;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          
                          // Modern Download Action Button
                          SizedBox(
                            height: 52, // Math input match
                            child: ElevatedButton(
                              onPressed: () {
                                provider.startDownload();
                                AppToast.show(
                                  context,
                                  "Download started! Saving to Desktop.",
                                  type: ToastType.success,
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                                backgroundColor: theme.colorScheme.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.download_for_offline_rounded, size: 20),
                                  SizedBox(width: 10),
                                  Text("Download"),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ];

              return isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: content.cast<Widget>(),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: content.cast<Widget>(),
                    );
            },
          ),
        ),
      ),
    );
  }
}
