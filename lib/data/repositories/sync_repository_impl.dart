import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:numriddle/core/network/dio_client.dart';
import 'package:numriddle/data/datasources/auth_session_manager.dart';
import 'package:numriddle/data/datasources/sync_remote_datasource.dart';
import 'package:numriddle/data/models/game_record_model.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/domain/entities/game_record.dart';
import 'package:numriddle/domain/repositories/sync_repository.dart';

class SyncRepositoryImpl implements SyncRepository {
  SyncRepositoryImpl(this._remote, this._sessionManager);
  final SyncRemoteDataSource _remote;
  final AuthSessionManager _sessionManager;

  static const _maxBatchSize = 100;

  @override
  Future<List<SyncPushItem>> push(List<GameRecord> records) async {
    if (records.isEmpty) return const [];
    final deviceId = await _sessionManager.ensureServerDeviceId();
    final all = <SyncPushItem>[];
    for (var start = 0; start < records.length; start += _maxBatchSize) {
      final end = (start + _maxBatchSize).clamp(0, records.length);
      final batch = records.sublist(start, end);
      final result = await _sessionManager.authorized(
        (token) => _remote.pushRecords(
          accessToken: token,
          deviceId: deviceId,
          records: batch
              .map((r) => GameRecordModel.fromEntity(r).toJson())
              .toList(growable: false),
        ),
      );
      final results = (result['results'] as List?) ?? const [];
      for (final item in results.whereType<Map>()) {
        all.add(
          SyncPushItem(
            clientId: item['clientId'] as String,
            status: _parseStatus(item['status'] as String?),
          ),
        );
      }
    }
    return all;
  }

  @override
  Future<SyncPullPage> pull({required String cursor}) async {
    final result = await _sessionManager.authorized(
      (token) => _remote.pullRecords(accessToken: token, cursor: cursor),
    );
    final rawRecords = (result['records'] as List?) ?? const [];
    final records = rawRecords
        .whereType<Map>()
        .map(
          (m) =>
              GameRecordModel.fromJson(Map<String, dynamic>.from(m)).toEntity(),
        )
        .toList();
    return SyncPullPage(
      records: records,
      nextCursor: result['nextCursor'] as String,
      hasMore: result['hasMore'] == true,
    );
  }

  @override
  Future<String> get deviceId => _sessionManager.ensureServerDeviceId();

  SyncPushStatus _parseStatus(String? wire) => switch (wire) {
    'accepted' => SyncPushStatus.accepted,
    'duplicate' => SyncPushStatus.duplicate,
    'conflict' => SyncPushStatus.conflict,
    _ => SyncPushStatus.conflict,
  };
}

final syncRepositoryProvider = Provider<SyncRepository>((ref) {
  return SyncRepositoryImpl(
    SyncRemoteDataSource(ref.watch(dioProvider)),
    ref.watch(authSessionManagerProvider),
  );
});
