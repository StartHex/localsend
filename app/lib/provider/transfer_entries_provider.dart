import 'package:localsend_app/model/persistence/transfer_entry.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Keep more entries than the legacy [receiveHistoryProvider] (30) because the
/// activity view is meant to feel like a chat history.
const _maxEntries = 200;

/// Stores the chat-like send/receive activity, grouped by peer in the UI.
final transferEntriesProvider = ReduxProvider<TransferEntriesService, List<TransferEntry>>((ref) {
  return TransferEntriesService(ref.read(persistenceProvider));
});

class TransferEntriesService extends ReduxNotifier<List<TransferEntry>> {
  final PersistenceService _persistence;

  TransferEntriesService(this._persistence);

  @override
  List<TransferEntry> init() => _persistence.getTransferEntries();
}

/// Adds a send or receive event. Newest entries come first.
class AddTransferEntryAction extends AsyncReduxAction<TransferEntriesService, List<TransferEntry>> {
  final TransferEntry entry;

  AddTransferEntryAction(this.entry);

  @override
  Future<List<TransferEntry>> reduce() async {
    if (!notifier._persistence.isSaveToHistory()) {
      return state;
    }
    final updated = [entry, ...state].take(_maxEntries).toList();
    await notifier._persistence.setTransferEntries(updated);
    return updated;
  }
}

/// Removes a single event.
class RemoveTransferEntryAction extends AsyncReduxAction<TransferEntriesService, List<TransferEntry>> {
  final String entryId;

  RemoveTransferEntryAction(this.entryId);

  @override
  Future<List<TransferEntry>> reduce() async {
    final updated = state.where((e) => e.id != entryId).toList();
    await notifier._persistence.setTransferEntries(updated);
    return updated;
  }
}

/// Removes all activity events for a given peer.
class RemovePeerActivityAction extends AsyncReduxAction<TransferEntriesService, List<TransferEntry>> {
  final String peerAlias;

  RemovePeerActivityAction(this.peerAlias);

  @override
  Future<List<TransferEntry>> reduce() async {
    final updated = state.where((e) => e.peerAlias != peerAlias).toList();
    await notifier._persistence.setTransferEntries(updated);
    return updated;
  }
}

/// Clears all activity events.
class ClearTransferEntriesAction extends AsyncReduxAction<TransferEntriesService, List<TransferEntry>> {
  @override
  Future<List<TransferEntry>> reduce() async {
    await notifier._persistence.setTransferEntries([]);
    return [];
  }
}
