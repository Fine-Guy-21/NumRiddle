import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:numriddle/data/models/game_record_model.dart';
import 'package:numriddle/domain/entities/game_record.dart';

class RecordsState {
  const RecordsState({this.records = const [], this.isLoaded = false});

  final List<GameRecord> records;
  final bool isLoaded;

  RecordsState copyWith({List<GameRecord>? records, bool? isLoaded}) =>
      RecordsState(
        records: records ?? this.records,
        isLoaded: isLoaded ?? this.isLoaded,
      );
}

final recordsControllerProvider =
    NotifierProvider<RecordsController, RecordsState>(RecordsController.new);

class RecordsController extends Notifier<RecordsState> {
  static const _recordsKey = 'numriddle.game_records.v1';

  bool _disposed = false;

  @override
  RecordsState build() {
    ref.onDispose(() => _disposed = true);
    _load();
    return const RecordsState();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_recordsKey);
    if (raw == null) {
      if (_disposed) return;
      state = state.copyWith(isLoaded: true);
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        if (_disposed) return;
        state = state.copyWith(isLoaded: true);
        return;
      }
      final records = decoded
          .whereType<Map>()
          .map((m) => GameRecordModel.fromJson(Map<String, dynamic>.from(m)))
          .map((m) => m.toEntity())
          .toList();
      if (_disposed) return;
      state = RecordsState(records: records, isLoaded: true);
    } on Object {
      if (_disposed) return;
      state = state.copyWith(isLoaded: true);
    }
  }

  Future<void> add(GameRecord record) async {
    final next = [record, ...state.records];
    state = state.copyWith(records: next);
    await _persist();
  }

  Future<void> setRecords(List<GameRecord> records) async {
    state = state.copyWith(records: List.of(records));
    await _persist();
  }

  Future<void> clear() async {
    state = state.copyWith(records: const []);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recordsKey);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final json = state.records
        .map((r) => GameRecordModel.fromEntity(r).toJson())
        .toList(growable: false);
    await prefs.setString(_recordsKey, jsonEncode(json));
  }
}
