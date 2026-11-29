import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:numriddle/core/network/debug_http_log_interceptor.dart';
import 'package:numriddle/features/multiplayer/domain/repositories/match_repository.dart';
import 'package:numriddle/core/widgets/failure_snackbar.dart';

class DuelScreen extends StatefulWidget {
  const DuelScreen({
    required this.repository,
    required this.matchId,
    required this.seat,
    this.roomCode,
    super.key,
  });

  final MatchRepository repository;
  final String matchId;
  final int seat;
  final String? roomCode;

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  static final _digits = [
    FilteringTextInputFormatter.allow(RegExp(r'[1-9]')),
    LengthLimitingTextInputFormatter(4),
  ];

  final _secretController = TextEditingController();
  final _guessController = TextEditingController();
  final List<Map<String, dynamic>> _guesses = [];
  MatchConnection? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _clock;
  Timer? _reconnect;
  String? _userId;
  String? _winnerUserId;
  String? _outcome;
  DateTime? _nextGuessAt;
  String _status = 'WAITING';
  int _lastSequence = 0;
  int _readyCount = 0;
  int _reconnectAttempts = 0;
  String? _currentTurnUserId;
  bool _ownSecretSet = false;
  bool _connected = false;
  bool _connecting = false;
  bool _sendingSecret = false;
  bool _sendingGuess = false;
  int _secondsRemaining = 0;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_updateCountdown);
    });
    unawaited(_connect(notifyFailure: true));
  }

  @override
  void dispose() {
    _clock?.cancel();
    _reconnect?.cancel();
    unawaited(_subscription?.cancel());
    unawaited(_channel?.close());
    _secretController.dispose();
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _connect({bool notifyFailure = false}) async {
    if (_connecting || !mounted) return;
    _connecting = true;
    try {
      _userId ??= await widget.repository.userId;
      final channel = await widget.repository.connectMatch(widget.matchId);
      if (!mounted) {
        await channel.close();
        return;
      }
      _channel = channel;
      _subscription = channel.stream.listen(
        _onFrame,
        onError: (Object error) => _scheduleReconnect(),
        onDone: _scheduleReconnect,
      );
      _reconnect?.cancel();
      _reconnectAttempts = 0;
      setState(() {
        _connected = true;
      });
      _sendSocketMessage({'type': 'resume', 'afterSequence': _lastSequence});
    } on Object catch (error) {
      if (mounted) {
        setState(() => _connected = false);
        if (notifyFailure) showFailureSnackBar(context, error);
      }
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _scheduleReconnect() {
    if (!mounted || _reconnect?.isActive == true) return;
    setState(() => _connected = false);
    _reconnectAttempts++;
    final seconds = (1 << (_reconnectAttempts - 1)).clamp(1, 30);
    _reconnect = Timer(Duration(seconds: seconds), () {
      unawaited(_connect());
    });
  }

  void _onFrame(dynamic raw) {
    try {
      final decoded = jsonDecode(raw as String);
      if (decoded is! Map<String, dynamic>) return;
      DebugHttpLogInterceptor.logSocket(
        'RECV',
        'ws://match/${widget.matchId}',
        decoded,
      );
      switch (decoded['type']) {
        case 'events':
          final events = decoded['events'];
          if (events is List) {
            for (final event in events.whereType<Map<String, dynamic>>()) {
              _applyEvent(event);
            }
          }
          if (decoded['hasMore'] == true) {
            _sendSocketMessage({
              'type': 'resume',
              'afterSequence': _lastSequence,
            });
          }
        case 'event':
          final event = decoded['event'];
          if (event is Map<String, dynamic>) _applyEvent(event);
        case 'error':
          if (mounted) {
            showMessageSnackBar(context, _messageFor(decoded['code']));
          }
        case 'connected':
          if (mounted) setState(() => _connected = true);
      }
    } on Object {
      if (mounted) {
        showMessageSnackBar(context, 'Received an invalid game update.');
      }
    }
  }

  void _applyEvent(Map<String, dynamic> event) {
    final sequence = event['sequence'];
    if (sequence is! int || sequence <= _lastSequence) return;
    _lastSequence = sequence;
    final type = event['type'];
    final payload = event['payload'];
    if (payload is! Map<String, dynamic>) return;

    setState(() {
      switch (type) {
        case 'PLAYER_JOINED':
          _status = 'SETTING_SECRETS';
        case 'SECRET_SET':
          _readyCount = (payload['readyCount'] as num?)?.toInt() ?? _readyCount;
          if (payload['userId'] == _userId) _ownSecretSet = true;
          _status = 'SETTING_SECRETS';
        case 'MATCH_STARTED':
          _status = 'LIVE';
          _currentTurnUserId = payload['currentTurnUserId'] as String?;
          _nextGuessAt = DateTime.tryParse(
            payload['nextGuessAt'] as String? ?? '',
          );
        case 'GUESS_SUBMITTED':
          _guesses.add(payload);
          _currentTurnUserId = payload['nextTurnUserId'] as String?;
          _nextGuessAt = DateTime.tryParse(
            payload['nextGuessAt'] as String? ?? '',
          );
        case 'MATCH_FINISHED':
          _status = 'FINISHED';
          _winnerUserId = payload['winnerUserId'] as String?;
          _outcome = payload['outcome'] as String?;
          _nextGuessAt = null;
      }
      _updateCountdown();
    });
  }

  void _updateCountdown() {
    final delay = _nextGuessAt?.difference(DateTime.now()).inSeconds ?? 0;
    _secondsRemaining = delay > 0 ? delay : 0;
  }

  int get _ownAttempts =>
      _guesses.where((guess) => guess['userId'] == _userId).length;
  bool get _isMyTurn => _currentTurnUserId == _userId;

  Future<void> _submitSecret() async {
    final secret = _secretController.text;
    if (!_validCode(secret) || _sendingSecret) return;
    setState(() {
      _sendingSecret = true;
    });
    _send({'type': 'set_secret', 'secret': secret});
    _secretController.clear();
    setState(() => _sendingSecret = false);
  }

  Future<void> _submitGuess() async {
    final guess = _guessController.text;
    if (!_validCode(guess) ||
        !_isMyTurn ||
        _secondsRemaining > 0 ||
        _sendingGuess) {
      return;
    }
    setState(() {
      _sendingGuess = true;
    });
    _send({
      'type': 'guess',
      'clientRequestId': const Uuid().v4(),
      'guess': guess,
    });
    _guessController.clear();
    setState(() => _sendingGuess = false);
  }

  void _send(Map<String, Object> message) {
    final channel = _channel;
    if (!_connected || channel == null) {
      showMessageSnackBar(
        context,
        'Reconnecting to the match. Try again shortly.',
      );
      return;
    }
    _sendSocketMessage(message);
  }

  void _sendSocketMessage(Map<String, Object> message) {
    DebugHttpLogInterceptor.logSocket(
      'SEND',
      'ws://match/${widget.matchId}',
      message,
    );
    _channel?.send(jsonEncode(message));
  }

  bool _validCode(String code) =>
      code.length == 4 &&
      RegExp(r'^[1-9]{4}$').hasMatch(code) &&
      code.split('').toSet().length == 4;

  String _messageFor(Object? code) => switch (code) {
    'turn_delay' => 'Wait until the 20-second turn interval ends.',
    'not_your_turn' => 'It is the other player’s turn.',
    'secret_already_set' => 'Your secret is already locked in.',
    'secret_selection_closed' => 'Secret selection has ended.',
    'attempts_exhausted' => 'You have used all 10 guesses.',
    'match_not_live' => 'This match is no longer active.',
    _ => 'The match could not accept that action. Reconnecting may help.',
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logic Guess duel'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Tooltip(
              message: _connected ? 'Connected' : 'Reconnecting',
              child: Icon(
                _connected ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                color: _connected ? colors.primary : colors.error,
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            children: [
              if (widget.roomCode != null) _roomCodePanel(context),
              const SizedBox(height: 16),
              _statusPanel(context),
              if (_status == 'WAITING') _waitingPanel(context),
              if (_status == 'SETTING_SECRETS') _secretPanel(context),
              if (_status == 'LIVE') _gamePanel(context),
              if (_status == 'FINISHED') _resultPanel(context),
              if (_status == 'LIVE' || _status == 'FINISHED') ...[
                const SizedBox(height: 22),
                Text('GUESS HISTORY', style: _eyebrow(colors.onSurfaceVariant)),
                const SizedBox(height: 8),
                if (_guesses.isEmpty)
                  Text(
                    'Guesses appear here as they are submitted.',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  )
                else
                  ..._guesses.reversed.map(
                    (guess) => _guessRow(context, guess),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _roomCodePanel(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF202521),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.key_rounded, color: Color(0xFFFFB15C)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('INVITE CODE', style: _eyebrow(const Color(0xFFB4B8B2))),
              SelectableText(
                widget.roomCode!,
                style: GoogleFonts.fredoka(
                  color: const Color(0xFFFBF8F1),
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Copy invite code',
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: widget.roomCode!)),
          icon: const Icon(Icons.copy_rounded, color: Colors.white),
        ),
      ],
    ),
  );

  Widget _statusPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = switch (_status) {
      'WAITING' => 'Waiting for opponent',
      'SETTING_SECRETS' => 'Choose your opponent’s code',
      'LIVE' => 'The duel is on',
      'FINISHED' => 'Round complete',
      _ => 'Connecting to match',
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.fredoka(
                color: colors.onSurface,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            'YOU: $_ownAttempts/10',
            style: _eyebrow(colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _waitingPanel(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Text(
      'Share the invite code. Both players will set a secret after the opponent joins.',
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );

  Widget _secretPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_ownSecretSet) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          'Secret locked. Waiting for both players ($_readyCount/2).',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Text(
          'Set the code your opponent must crack. Use four different digits from 1 to 9.',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _secretController,
          keyboardType: TextInputType.number,
          inputFormatters: _digits,
          maxLength: 4,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            labelText: 'Your secret code',
            counterText: '',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed:
              !_connected ||
                  _sendingSecret ||
                  !_validCode(_secretController.text)
              ? null
              : _submitSecret,
          child: Text(_sendingSecret ? 'Sending…' : 'Lock in secret'),
        ),
      ],
    );
  }

  Widget _gamePanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canGuess = _isMyTurn && _secondsRemaining == 0 && _ownAttempts < 10;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Text(
          _isMyTurn
              ? _secondsRemaining > 0
                    ? 'Your turn in ${_secondsRemaining}s'
                    : 'Your turn'
              : _secondsRemaining > 0
              ? 'Opponent’s turn in ${_secondsRemaining}s'
              : 'Opponent’s turn',
          style: GoogleFonts.fredoka(
            color: canGuess ? const Color(0xFF2E9F78) : colors.onSurface,
            fontSize: 21,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'A 20-second pause follows every guess. There is no overall game timer.',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _guessController,
          enabled: canGuess && !_sendingGuess,
          keyboardType: TextInputType.number,
          inputFormatters: _digits,
          maxLength: 4,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(
            labelText: 'Guess the opponent’s code',
            counterText: '',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed:
              !canGuess || _sendingGuess || !_validCode(_guessController.text)
              ? null
              : _submitGuess,
          child: Text(_sendingGuess ? 'Sending…' : 'Submit guess'),
        ),
      ],
    );
  }

  Widget _resultPanel(BuildContext context) {
    final text = _outcome == 'DRAW'
        ? 'Draw. Both players used all 10 guesses.'
        : _winnerUserId == _userId
        ? 'You cracked the code first.'
        : 'Your opponent cracked your code first.';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        text,
        style: GoogleFonts.fredoka(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: _outcome == 'DRAW'
              ? Theme.of(context).colorScheme.onSurface
              : _winnerUserId == _userId
              ? const Color(0xFF2E9F78)
              : const Color(0xFFF0564A),
        ),
      ),
    );
  }

  Widget _guessRow(BuildContext context, Map<String, dynamic> guess) {
    final colors = Theme.of(context).colorScheme;
    final own = guess['userId'] == _userId;
    final exact = (guess['exactCount'] as num?)?.toInt() ?? 0;
    final present = (guess['presentCount'] as num?)?.toInt() ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(
              own ? 'YOU' : 'THEM',
              style: _eyebrow(colors.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              '${guess['guess']}',
              style: GoogleFonts.fredoka(
                color: colors.onSurface,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _countPill('Exact', exact, const Color(0xFF2E9F78)),
          const SizedBox(width: 6),
          _countPill('Misplaced', present, const Color(0xFFED713E)),
        ],
      ),
    );
  }

  Widget _countPill(String label, int value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      '$label $value',
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );

  TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
    fontSize: 10,
    fontWeight: FontWeight.w800,
    letterSpacing: .7,
    color: color,
  );
}
