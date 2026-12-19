import 'package:numriddle/domain/entities/game_record.dart';

abstract final class GameRecordMerger {
  /// Merges two record lists by [GameRecord.clientId].
  ///
  /// Local records win on collision — they are assumed to be the freshest.
  /// Result order is unspecified; callers should sort as needed.
  static List<GameRecord> merge({
    required Iterable<GameRecord> local,
    required Iterable<GameRecord> remote,
  }) {
    final merged = <String, GameRecord>{
      for (final record in local) record.clientId: record,
    };
    for (final record in remote) {
      merged.putIfAbsent(record.clientId, () => record);
    }
    return merged.values.toList();
  }
}
