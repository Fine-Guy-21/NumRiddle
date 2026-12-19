import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:numriddle/data/repositories/sync_repository_impl.dart';
import 'package:numriddle/domain/entities/game_record.dart';
import 'package:numriddle/domain/repositories/sync_repository.dart';

/// Stateless orchestration over the sync repository. No cursor state is stored
/// here — callers (session controller during sign-in merge, or a periodic
/// sync runner) manage persistence of the pull cursor in
/// `numriddle.sync.cursor.v1.<deviceId>`.
final syncControllerProvider = Provider<SyncController>((ref) {
  return SyncController(ref.watch(syncRepositoryProvider));
});

class SyncController {
  SyncController(this._repo);
  final SyncRepository _repo;

  Future<List<SyncPushItem>> push(List<GameRecord> records) =>
      _repo.push(records);

  /// Pulls one page from [cursor].
  Future<SyncPullPage> pullPage(String cursor) => _repo.pull(cursor: cursor);

  /// Pulls *all* server records starting from cursor `0`.
  ///
  /// Used during the sign-in merge flow so we know how many account records
  /// exist before prompting the user.
  Future<SyncPullAllResult> pullAll() async {
    final all = <GameRecord>[];
    var cursor = '0';
    var hasMore = true;
    while (hasMore) {
      final page = await _repo.pull(cursor: cursor);
      all.addAll(page.records);
      cursor = page.nextCursor;
      hasMore = page.hasMore;
    }
    return SyncPullAllResult(records: all, cursor: cursor);
  }

  Future<String> get deviceId => _repo.deviceId;
}

class SyncPullAllResult {
  const SyncPullAllResult({required this.records, required this.cursor});
  final List<GameRecord> records;
  final String cursor;
}
