import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:numriddle/core/network/dio_provider.dart';
import 'package:numriddle/features/multiplayer/data/multiplayer_api.dart';
import 'package:numriddle/features/multiplayer/data/repositories/match_repository_impl.dart';
import 'package:numriddle/features/multiplayer/domain/repositories/match_repository.dart';

final multiplayerApiProvider = Provider<MultiplayerApi>(
  (ref) => MultiplayerApi(dio: ref.watch(dioClientProvider)),
);

final matchRepositoryProvider = Provider<MatchRepository>(
  (ref) => MatchRepositoryImpl(ref.watch(multiplayerApiProvider)),
);
