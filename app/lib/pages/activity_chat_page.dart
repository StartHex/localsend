import 'package:flutter/material.dart';
import 'package:localsend_app/model/persistence/transfer_entry.dart';
import 'package:localsend_app/provider/transfer_entries_provider.dart';
import 'package:localsend_app/util/activity_l10n.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// A chat-like conversation with a single peer, showing every file/message
/// that was sent to or received from them as a message bubble.
class ActivityChatPage extends StatelessWidget {
  final String peerAlias;

  const ActivityChatPage({required this.peerAlias, super.key});

  @override
  Widget build(BuildContext context) {
    final allEntries = context.watch(transferEntriesProvider);
    final entries = allEntries.where((e) => e.peerAlias == peerAlias).toList();
    // Oldest first, like a chat timeline.
    entries.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    return Scaffold(
      appBar: AppBar(
        title: Text(peerAlias),
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              tooltip: activityText(context, '清空此会话', 'Clear conversation'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(activityText(context, '清空此会话', 'Clear conversation')),
                    content: Text(activityText(context, '删除与 $peerAlias 的所有往来记录？', 'Delete all activity with $peerAlias?')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(activityText(context, '取消', 'Cancel')),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: Text(activityText(context, '删除', 'Delete')),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) {
                  await context.redux(transferEntriesProvider).dispatchAsync(RemovePeerActivityAction(peerAlias));
                }
              },
            ),
        ],
      ),
      body: entries.isEmpty
          ? Center(
              child: Text(
                activityText(context, '还没有往来记录', 'No activity yet'),
                style: const TextStyle(color: Colors.grey),
              ),
            )
          : ResponsiveListView(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              children: [
                for (final entry in entries) _ActivityBubble(entry: entry),
                const SizedBox(height: 20),
              ],
            ),
    );
  }
}

class _ActivityBubble extends StatelessWidget {
  final TransferEntry entry;

  const _ActivityBubble({required this.entry});

  IconData _iconFor(FileType type) {
    return switch (type) {
      FileType.image => Icons.image,
      FileType.video => Icons.video_file,
      FileType.pdf => Icons.picture_as_pdf,
      FileType.text => Icons.text_fields,
      FileType.apk => Icons.android,
      FileType.other => Icons.insert_drive_file,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fileType = FileType.values[entry.fileTypeIndex.clamp(0, FileType.values.length - 1)];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Row(
        mainAxisAlignment: entry.outgoing ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: entry.outgoing ? colorScheme.primaryContainer : colorScheme.secondaryContainer,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(entry.outgoing ? 16 : 4),
                  bottomRight: Radius.circular(entry.outgoing ? 4 : 16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        entry.isMessage ? Icons.chat_bubble_outline : _iconFor(fileType),
                        size: 18,
                        color: entry.outgoing ? colorScheme.onPrimaryContainer : colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          entry.fileName,
                          style: TextStyle(
                            fontSize: 15,
                            color: entry.outgoing ? colorScheme.onPrimaryContainer : colorScheme.onSecondaryContainer,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!entry.isMessage)
                        Text(
                          entry.fileSize.asReadableFileSize,
                          style: TextStyle(
                            fontSize: 11,
                            color: (entry.outgoing ? colorScheme.onPrimaryContainer : colorScheme.onSecondaryContainer).withValues(alpha: 0.75),
                          ),
                        ),
                      if (!entry.isMessage) const SizedBox(width: 10),
                      Text(
                        formatActivityTime(context, entry.timestamp),
                        style: TextStyle(
                          fontSize: 11,
                          color: (entry.outgoing ? colorScheme.onPrimaryContainer : colorScheme.onSecondaryContainer).withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        entry.success ? Icons.check : Icons.error_outline,
                        size: 13,
                        color: entry.success
                            ? (entry.outgoing ? colorScheme.onPrimaryContainer : colorScheme.onSecondaryContainer).withValues(alpha: 0.75)
                            : colorScheme.error,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
