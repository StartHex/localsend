/// A single transfer event (sent or received) shown in the "Activity" chat-like
/// history.
///
/// This model deliberately uses hand-written JSON serialization instead of
/// dart_mappable: the model is created by both the Dart send/receive code and
/// is persisted as plain JSON, and keeping it free of code generation makes the
/// feature buildable without running build_runner.
class TransferEntry {
  /// Unique id of this event.
  final String id;

  /// `true` when this device sent the file, `false` when it was received.
  final bool outgoing;

  /// The other device's alias (used as the conversation key).
  final String peerAlias;

  /// The other device's IP, when available.
  final String? peerIp;

  /// File name, or the message body when [isMessage] is true.
  final String fileName;

  /// `FileType.index` is stored so the model does not depend on the mappable enum.
  final int fileTypeIndex;

  final int fileSize;
  final bool isMessage;

  /// `true` if the transfer finished successfully, `false` if it failed.
  final bool success;

  final DateTime timestamp;

  const TransferEntry({
    required this.id,
    required this.outgoing,
    required this.peerAlias,
    required this.peerIp,
    required this.fileName,
    required this.fileTypeIndex,
    required this.fileSize,
    required this.isMessage,
    required this.success,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'outgoing': outgoing,
        'peerAlias': peerAlias,
        'peerIp': peerIp,
        'fileName': fileName,
        'fileTypeIndex': fileTypeIndex,
        'fileSize': fileSize,
        'isMessage': isMessage,
        'success': success,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  static TransferEntry fromJson(Map<String, dynamic> map) {
    return TransferEntry(
      id: map['id'] as String? ?? '',
      outgoing: map['outgoing'] as bool? ?? false,
      peerAlias: map['peerAlias'] as String? ?? '',
      peerIp: map['peerIp'] as String?,
      fileName: map['fileName'] as String? ?? '',
      fileTypeIndex: map['fileTypeIndex'] as int? ?? 0,
      fileSize: map['fileSize'] as int? ?? 0,
      isMessage: map['isMessage'] as bool? ?? false,
      success: map['success'] as bool? ?? true,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int? ?? 0),
    );
  }
}
