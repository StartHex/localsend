import 'package:flutter/material.dart';
import 'package:localsend_app/model/persistence/transfer_entry.dart';
import 'package:localsend_app/pages/activity_chat_page.dart';
import 'package:localsend_app/provider/transfer_entries_provider.dart';
import 'package:localsend_app/util/activity_l10n.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// The "Activity" tab: a list of conversations grouped by peer device.
/// Tapping a conversation opens a chat-like history of everything sent to or
/// received from that device.
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final entries = context.watch(transferEntriesProvider);

    // Group by peer, newest conversation first.
    final groups = <String, List<TransferEntry>>{};
    for (final entry in entries) {
      groups.putIfAbsent(entry.peerAlias, () => []).add(entry);
    }
    final conversations = groups.entries.toList()
      ..sort((a, b) {
        final aLatest = a.value.map((e) => e.timestamp).reduce((x, y) => x.isAfter(y) ? x : y);
        final bLatest = b.value.map((e) => e.timestamp).reduce((x, y) => x.isAfter(y) ? x : y);
        return bLatest.compareTo(aLatest);
      });

    return Scaffold(
      appBar: AppBar(
        title: Text(activityText(context, '往来', 'Activity')),
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              tooltip: activityText(context, '清空全部', 'Clear all'),
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(activityText(context, '清空全部往来', 'Clear all activity')),
                    content: Text(activityText(context, '删除所有设备的收发记录？', 'Delete the send/receive history for all devices?')),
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
                  await context.redux(transferEntriesProvider).dispatchAsync(ClearTransferEntriesAction());
                }
              },
            ),
        ],
      ),
      body: conversations.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_outline, size: 72, color: Colors.grey.withValues(alpha: 0.5)),
                  const SizedBox(height: 16),
                  Text(
                    activityText(context, '还没有往来记录', 'No activity yet'),
                    style: const TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Text(
                      activityText(context, '收发文件后，这里会按设备显示成一段段对话。', 'After sending or receiving files, conversations with each device appear here.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          : ResponsiveListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                for (final conversation in conversations)
                  _ConversationTile(
                    peerAlias: conversation.key,
                    entries: conversation.value,
                    onTap: () async {
                      final peerIp = conversation.value
                          .map((e) => e.peerIp)
                          .firstWhere((ip) => ip != null && ip.isNotEmpty, orElse: () => null);
                      await context.push(() => ActivityChatPage(peerAlias: conversation.key, peerIp: peerIp));
                    },
                  ),
              ],
            ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final String peerAlias;
  final List<TransferEntry> entries;
  final VoidCallback onTap;

  const _ConversationTile({
    required this.peerAlias,
    required this.entries,
    required this.onTap,
  });

  String _summary(BuildContext context, TransferEntry entry) {
    final direction = entry.outgoing
        ? activityText(context, '已发送', 'Sent')
        : activityText(context, '已收到', 'Received');
    if (entry.isMessage) {
      return '$direction: ${entry.fileName}';
    }
    final fileType = FileType.values[entry.fileTypeIndex.clamp(0, FileType.values.length - 1)];
    final typeLabel = switch (fileType) {
      FileType.image => activityText(context, '图片', 'Image'),
      FileType.video => activityText(context, '视频', 'Video'),
      FileType.pdf => activityText(context, 'PDF', 'PDF'),
      FileType.text => activityText(context, '文本', 'Text'),
      FileType.apk => 'APK',
      FileType.other => activityText(context, '文件', 'File'),
    };
    return '$direction $typeLabel · ${entry.fileSize.asReadableFileSize}';
  }

  @override
  Widget build(BuildContext context) {
    final latest = entries.reduce((a, b) => a.timestamp.isAfter(b.timestamp) ? a : b);

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        child: Text(
          peerAlias.isEmpty ? '?' : peerAlias[0].toUpperCase(),
          style: const TextStyle(fontSize: 18),
        ),
      ),
      title: Text(
        peerAlias,
        style: const TextStyle(fontWeight: FontWeight.w500),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Row(
        children: [
          Icon(
            latest.outgoing ? Icons.north_east : Icons.south_west,
            size: 13,
            color: latest.success ? Colors.grey : Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              _summary(context, latest),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatActivityTime(context, latest.timestamp),
            style: const TextStyle(color: Colors.grey, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${entries.length}',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
