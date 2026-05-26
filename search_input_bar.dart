import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import '../providers/download_provider.dart';
import 'toast_notification.dart';

class SearchInputBar extends StatefulWidget {
  const SearchInputBar({super.key});

  @override
  State<SearchInputBar> createState() => _SearchInputBarState();
}

class _SearchInputBarState extends State<SearchInputBar> {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isHovered = false;

  @override
  void dispose() {
    _urlController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Paste clipboard text to field
  Future<void> _pasteFromClipboard() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    if (clipboardData != null && clipboardData.text != null) {
      setState(() {
        _urlController.text = clipboardData.text!;
      });
      AppToast.show(context, "URL pasted from clipboard", type: ToastType.info);
    } else {
      AppToast.show(context, "Clipboard is empty or does not contain text", type: ToastType.error);
    }
  }

  void _triggerSearch(DownloadProvider provider) async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      AppToast.show(context, "Please enter a valid YouTube URL first.", type: ToastType.error);
      return;
    }
    
    await provider.fetchVideo(url);
    
    if (provider.searchStatus == SearchStatus.error) {
      AppToast.show(
        context, 
        provider.searchError ?? "Unknown error searching URL.", 
        type: ToastType.error
      );
    } else if (provider.searchStatus == SearchStatus.success) {
      AppToast.show(context, "Video metadata successfully retrieved!", type: ToastType.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = Provider.of<DownloadProvider>(context);
    final isSearching = provider.searchStatus == SearchStatus.searching;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.primary.withOpacity(
                _focusNode.hasFocus ? 0.15 : (_isHovered ? 0.08 : 0.02)
              ),
              blurRadius: 20,
              spreadRadius: 2,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Row(
          children: [
            // Expanded text input box
            Expanded(
              child: Stack(
                alignment: Alignment.centerRight,
                children: [
                  TextField(
                    controller: _urlController,
                    focusNode: _focusNode,
                    onSubmitted: (_) => _triggerSearch(provider),
                    onChanged: (text) => setState(() {}),
                    style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: "Paste a YouTube link here (e.g., https://youtube.com/watch?v=...)",
                      prefixIcon: Icon(
                        Icons.link_rounded,
                        color: _focusNode.hasFocus ? theme.colorScheme.primary : const Color(0xFF64748B),
                      ),
                      // Extra padding on right to prevent text overlapping actions
                      contentPadding: const EdgeInsets.only(
                        left: 20,
                        right: 100,
                        top: 22,
                        bottom: 22,
                      ),
                    ),
                  ),
                  
                  // Action buttons on the right side of the text field
                  Padding(
                    padding: const EdgeInsets.only(right: 12.0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_urlController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 20),
                            color: const Color(0xFF64748B),
                            onPressed: () {
                              setState(() {
                                _urlController.clear();
                                provider.clearSearch();
                              });
                            },
                          ),
                        IconButton(
                          icon: const Icon(Icons.paste_rounded, size: 20),
                          tooltip: "Paste from Clipboard",
                          color: theme.colorScheme.primary,
                          onPressed: _pasteFromClipboard,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            
            // Prominent "Get Video" action button
            SizedBox(
              height: 64, // Math match height with input field
              child: ElevatedButton(
                onPressed: isSearching ? null : () => _triggerSearch(provider),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: theme.colorScheme.primary.withOpacity(0.6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: isSearching
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SpinKitRing(
                            color: Colors.white,
                            size: 20,
                            lineWidth: 2,
                          ),
                          SizedBox(width: 12),
                          Text("Fetching..."),
                        ],
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search_rounded, size: 20),
                          SizedBox(width: 10),
                          Text("Get Video"),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
