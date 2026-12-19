import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum GameSound { button, key, attempt, helpOpen, helpClose, win, loss }

class GameAudio {
  static const int _poolSize = 8;
  static const String _musicAsset = 'audios/music_bach_prelude_loop.mp3';
  static const double _musicVolume = .05;

  static final AudioContext _effectsAudioContext = AudioContext(
    android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
  );

  static const Map<GameSound, String> _files = {
    GameSound.button: 'sfx_button.wav',
    GameSound.key: 'sfx_key.wav',
    GameSound.attempt: 'sfx_attempt.wav',
    GameSound.helpOpen: 'sfx_help_open.wav',
    GameSound.helpClose: 'sfx_help_close.wav',
    GameSound.win: 'sfx_win.wav',
    GameSound.loss: 'sfx_loss.wav',
  };

  final AudioPlayer _music = AudioPlayer();
  Map<GameSound, AudioPool> _pools = {};
  Future<Map<GameSound, AudioPool>>? _loading;

  bool _enabled = false;
  bool _appActive = true;
  bool _unavailable = false;
  bool _musicPlaying = false;
  bool _musicUnavailable = false;

  Future<Map<GameSound, AudioPool>> _createPools() async {
    final pools = <GameSound, AudioPool>{};
    for (final entry in _files.entries) {
      try {
        pools[entry.key] = await AudioPool.create(
          source: AssetSource('audios/${entry.value}'),
          minPlayers: entry.key == GameSound.key ? _poolSize : 2,
          maxPlayers: _poolSize,
          audioContext: _effectsAudioContext,
        );
      } on MissingPluginException {
        _unavailable = true;
        break;
      } on PlatformException {
        _unavailable = true;
        break;
      } on Object {
        // A missing or invalid sound only disables that sound.
      }
    }
    return pools;
  }

  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    if (!enabled) {
      _musicPlaying = false;
      try {
        await _music.stop();
      } on Object {
        // Muting must remain safe if the audio plugin is unavailable.
      }
      final loading = _loading;
      if (loading == null) return;
      try {
        final pools = await loading;
        if (!_enabled && identical(_loading, loading)) {
          _loading = null;
          _pools = {};
          await Future.wait(pools.values.map((pool) => pool.dispose()));
        }
      } on Object {
        if (identical(_loading, loading)) _loading = null;
      }
      return;
    }
    if (!_appActive || _unavailable) return;
    try {
      final loading = _loading ??= _createPools();
      final pools = await loading;
      if (!_enabled || !_appActive) return;
      _pools = pools;
      if (_musicUnavailable || _musicPlaying) return;
      await _music.setReleaseMode(ReleaseMode.loop);
      if (!_enabled || !_appActive) return;
      await _music.play(AssetSource(_musicAsset), volume: _musicVolume);
      if (!_enabled || !_appActive) {
        _musicPlaying = false;
        await _music.stop();
        return;
      }
      _musicPlaying = true;
    } on MissingPluginException {
      _unavailable = true;
    } on PlatformException {
      _unavailable = true;
    } on Object {
      _musicUnavailable = true;
    }
  }

  Future<void> setAppActive(bool active) async {
    _appActive = active;
    if (!active) {
      _musicPlaying = false;
      try {
        await _music.stop();
      } on Object {
        // Backgrounding must remain safe if the audio plugin is unavailable.
      }
      return;
    }
    if (_enabled) await setEnabled(true);
  }

  Future<void> play(GameSound sound) async {
    if (!_enabled || !_appActive || _unavailable) return;
    try {
      final pools = _pools.isEmpty
          ? await (_loading ??= _createPools())
          : _pools;
      if (!_enabled || !_appActive || _unavailable) return;
      final pool = pools[sound];
      if (pool == null) return;
      await pool.start(volume: sound == GameSound.win ? .6 : .32);
    } on MissingPluginException {
      _unavailable = true;
    } on PlatformException {
      _unavailable = true;
    } on Object {
      // A failed effect must never crash the app.
    }
  }

  Future<void> dispose() async {
    _enabled = false;
    final pools = _pools;
    _pools = {};
    _loading = null;
    try {
      await _music.dispose();
    } on Object {
      // Ignore teardown failures.
    }
    await Future.wait(
      pools.values.map((pool) async {
        try {
          await pool.dispose();
        } on Object {
          // Ignore teardown failures.
        }
      }),
    );
  }
}

final gameAudioProvider = Provider<GameAudio>((ref) {
  final audio = GameAudio();
  ref.onDispose(() => unawaited(audio.dispose()));
  return audio;
});
