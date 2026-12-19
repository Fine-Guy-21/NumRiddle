import 'package:numriddle/domain/entities/game_record.dart';

abstract class SyncRepository {
  /// Pushes local records to the server. Returns per-record outcomes.
  Future<List<SyncPushItem>> push(List<GameRecord> records);

  /// Pulls records from the server starting after [cursor].
  Future<SyncPullPage> pull({required String cursor});

  /// The server-issued device id for the current session.
  Future<String> get deviceId;
}

enum SyncPushStatus { accepted, duplicate, conflict }

class SyncPushItem {
  const SyncPushItem({required this.clientId, required this.status});
  final String clientId;
  final SyncPushStatus status;
}

class SyncPullPage {
  const SyncPullPage({
    required this.records,
    required this.nextCursor,
    required this.hasMore,
  });
  final List<GameRecord> records;

  /// BigInt serialized as decimal string by the backend.
  final String nextCursor;

  final bool hasMore;
}
