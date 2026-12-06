import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

enum GameSound { button, key, attempt, helpOpen, helpClose, win, loss }

class GameAudio {
  static const int _poolSize = 8;

  static const String _musicAsset = 'audios/music_bach_prelude_loop.mp3';
  // The MP3 is mastered louder than the WAV. Use .12 if you switch to the WAV.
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

// import 'dart:math' as math;
// import 'dart:typed_data';

// import 'package:audioplayers/audioplayers.dart';
// import 'package:flutter/services.dart';

// enum GameSound { button, key, attempt, helpOpen, helpClose, win, loss }

// class GameAudio {
//   final AudioPlayer _music = AudioPlayer();
//   final AudioPlayer _effects = AudioPlayer();
//   bool _enabled = false;
//   bool _unavailable = false;

//   Future<void> setEnabled(bool enabled) async {
//     _enabled = enabled;
//     if (_unavailable) return;
//     try {
//       if (!enabled) {
//         await _music.stop();
//         await _effects.stop();
//         return;
//       }
//       await _music.setReleaseMode(ReleaseMode.loop);
//       await _music.play(
//         BytesSource(_backgroundTrack, mimeType: 'audio/wav'),
//         volume: .12,
//       );
//     } on MissingPluginException {
//       _unavailable = true;
//     } on PlatformException {
//       _unavailable = true;
//     }
//   }

//   Future<void> play(GameSound sound) async {
//     if (!_enabled || _unavailable) return;
//     try {
//       await _effects.play(
//         BytesSource(_effect(sound), mimeType: 'audio/wav'),
//         volume: sound == GameSound.win ? .6 : .32,
//       );
//     } on MissingPluginException {
//       _unavailable = true;
//     } on PlatformException {
//       _unavailable = true;
//     }
//   }

//   Future<void> dispose() async {
//     await _music.dispose();
//     await _effects.dispose();
//   }

//   static final Uint8List _backgroundTrack = _makeBackgroundTrack();

//   static Uint8List _effect(GameSound sound) {
//     final notes = switch (sound) {
//       GameSound.button => const [660.0],
//       GameSound.key => const [740.0],
//       GameSound.attempt => const [490.0, 660.0],
//       GameSound.helpOpen => const [440.0, 587.0],
//       GameSound.helpClose => const [587.0, 440.0],
//       GameSound.win => const [523.0, 659.0, 784.0, 1047.0],
//       GameSound.loss => const [392.0, 330.0, 262.0, 220.0],
//     };
//     final noteLength = switch (sound) {
//       GameSound.button => .045,
//       GameSound.key => .055,
//       GameSound.attempt => .10,
//       GameSound.helpOpen || GameSound.helpClose => .09,
//       GameSound.win || GameSound.loss => .14,
//     };
//     final sampleRate = 22050;
//     final framesPerNote = (sampleRate * noteLength).round();
//     final samples = List<double>.filled(framesPerNote * notes.length, 0);
//     for (var index = 0; index < samples.length; index++) {
//       final note = notes[index ~/ framesPerNote];
//       final localFrame = index % framesPerNote;
//       final progress = localFrame / framesPerNote;
//       final attack = (progress / .12).clamp(0.0, 1.0);
//       final decay = math.exp(-progress * 3.8);
//       samples[index] =
//           math.sin(2 * math.pi * note * localFrame / sampleRate) *
//           attack *
//           decay *
//           .62;
//     }
//     return _wave(samples, sampleRate);
//   }

//   static Uint8List _makeBackgroundTrack() {
//     const sampleRate = 22050;
//     const secondsPerChord = 1.8;
//     const chords = [
//       [261.63, 329.63, 392.00, 493.88],
//       [220.00, 261.63, 329.63, 392.00],
//       [174.61, 220.00, 261.63, 329.63],
//       [196.00, 246.94, 293.66, 392.00],
//     ];
//     final totalFrames = (sampleRate * secondsPerChord * chords.length).round();
//     final samples = List<double>.generate(totalFrames, (frame) {
//       final time = frame / sampleRate;
//       final chordIndex = (time / secondsPerChord).floor().clamp(0, 3);
//       final chord = chords[chordIndex];
//       final chordSound = chord.fold<double>(
//         0,
//         (sum, frequency) =>
//             sum + math.sin(2 * math.pi * frequency * time) * .25,
//       );
//       final edgeFade = math.min(
//         1,
//         math.min(time / .18, (totalFrames / sampleRate - time) / .18),
//       );
//       final swell = .72 + .28 * math.sin(2 * math.pi * .22 * time);
//       return chordSound * edgeFade * swell * .19;
//     });
//     return _wave(samples, sampleRate);
//   }

//   static Uint8List _wave(List<double> samples, int sampleRate) {
//     const headerLength = 44;
//     final bytes = ByteData(headerLength + samples.length * 2);
//     void writeText(int offset, String value) {
//       for (var index = 0; index < value.length; index++) {
//         bytes.setUint8(offset + index, value.codeUnitAt(index));
//       }
//     }

//     writeText(0, 'RIFF');
//     bytes.setUint32(4, bytes.lengthInBytes - 8, Endian.little);
//     writeText(8, 'WAVE');
//     writeText(12, 'fmt ');
//     bytes.setUint32(16, 16, Endian.little);
//     bytes.setUint16(20, 1, Endian.little);
//     bytes.setUint16(22, 1, Endian.little);
//     bytes.setUint32(24, sampleRate, Endian.little);
//     bytes.setUint32(28, sampleRate * 2, Endian.little);
//     bytes.setUint16(32, 2, Endian.little);
//     bytes.setUint16(34, 16, Endian.little);
//     writeText(36, 'data');
//     bytes.setUint32(40, samples.length * 2, Endian.little);
//     for (var index = 0; index < samples.length; index++) {
//       bytes.setInt16(
//         headerLength + index * 2,
//         (samples[index].clamp(-1.0, 1.0) * 32767).round(),
//         Endian.little,
//       );
//     }
//     return bytes.buffer.asUint8List();
//   }
// }
