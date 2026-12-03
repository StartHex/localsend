import 'package:flutter/material.dart';
import 'package:localsend_app/model/persistence/transfer_entry.dart';
import 'package:localsend_app/provider/activity_send_provider.dart';
import 'package:localsend_app/provider/selection/selected_sending_files_provider.dart';
import 'package:localsend_app/provider/transfer_entries_provider.dart';
import 'package:localsend_app/util/activity_l10n.dart';
import 'package:localsend_app/util/native/file_picker.dart';
import 'package:localsend_app/widget/dialogs/add_file_dialog.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/util/file_size_helper.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// A chat-like conversation with a single peer, showing every file/message
/// that was sent to or received from them as a message bubble.
///
/// It also lets you send a text message or pick files right from here, so the
/// whole send/receive flow lives in one place.
class ActivityChatPage extends StatefulWidget {
  final String peerAlias;
  final String? peerIp;

  const ActivityChatPage({
    required this.peerAlias,
    this.peerIp,
    super.key,
  });

  @override
  State<ActivityChatPage> createState() => _ActivityChatPageState();
}

class _ActivityChatPageState extends State<ActivityChatPage> with Refena {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    final ok = await ref.read(activitySendProvider).sendText(
          alias: widget.peerAlias,
          ip: widget.peerIp,
          text: text,
        );
    if (!mounted) {
      return;
    }
    setState(() => _sending = false);
    if (ok) {
      _controller.clear();
    } else {
      _showPeerUnreachable();
    }
  }

  Future<void> _pickAndSend() async {
    if (_sending) {
      return;
    }
    ref.redux(selectedSendingFilesProvider).dispatch(ClearSelectionAction());
    await AddFileDialog.open(context: context, options: FilePickerOption.getOptionsForPlatform());
    final files = ref.read(selectedSendingFilesProvider);
    if (files.isEmpty || !mounted) {
      return;
    }
    ref.redux(selectedSendingFilesProvider).dispatch(ClearSelectionAction());
    setState(() => _sending = true);
    final ok = await ref.read(activitySendProvider).sendFiles(
          alias: widget.peerAlias,
          ip: widget.peerIp,
          files: files,
        );
    if (!mounted) {
      return;
    }
    setState(() => _sending = false);
    if (!ok) {
      _showPeerUnreachable();
    }
  }

  void _showPeerUnreachable() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(activityText(context, '无法连接 ${widget.peerAlias}，请确认对方在线', 'Cannot reach ${widget.peerAlias}, make sure the peer is online')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allEntries = context.watch(transferEntriesProvider);
    final entries = allEntries.where((e) => e.peerAlias == widget.peerAlias).toList();
    // Oldest first, like a chat timeline.
    entries.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.peerAlias),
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
                    content: Text(activityText(context, '删除与 ${widget.peerAlias} 的所有往来记录？', 'Delete all activity with ${widget.peerAlias}?')),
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
                  await context.redux(transferEntriesProvider).dispatchAsync(RemovePeerActivityAction(widget.peerAlias));
                }
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      activityText(context, '还没有往来记录，发条消息开始吧', 'No activity yet, send a message to start'),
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
          ),
          _buildComposer(context),
        ],
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.4), width: 0.5)),
      ),
      padding: EdgeInsets.only(
        left: 8,
        right: 8,
        top: 8,
        bottom: 8 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: activityText(context, '发送文件', 'Send file'),
              icon: const Icon(Icons.attach_file),
              onPressed: _sending ? null : _pickAndSend,
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendText(),
                decoration: InputDecoration(
                  hintText: activityText(context, '发消息…', 'Message…'),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _sending
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton.filled(
                    tooltip: activityText(context, '发送', 'Send'),
                    icon: const Icon(Icons.send),
                    onPressed: _sendText,
                  ),
          ],
        ),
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
