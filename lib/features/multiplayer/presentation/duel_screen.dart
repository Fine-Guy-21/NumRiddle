import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:numriddle/core/network/debug_http_log_interceptor.dart';
import 'package:numriddle/core/router/route_names.dart';
import 'package:numriddle/core/theme/numriddle_widgets.dart';
import 'package:numriddle/core/widgets/error_snackbar.dart';
import 'package:numriddle/data/repositories/auth_repository_impl.dart';
import 'package:numriddle/data/repositories/match_repository_impl.dart';
import 'package:numriddle/domain/entities/match_room.dart';
import 'package:numriddle/domain/repositories/match_repository.dart';

const _win = Color(0xFF2E9F78);
const _loss = Color(0xFFF0564A);
const _orange = Color(0xFFEF7045);
const _amber = Color(0xFFFFB15C);
const _edge = Color(0xFFE5DDC9);

class DuelScreen extends ConsumerStatefulWidget {
  static const routeName = RouteNames.duel;
  const DuelScreen({
    required this.matchId,
    required this.seat,
    this.roomCode,
    super.key,
  });

  final String matchId;
  final int seat;
  final String? roomCode;

  @override
  ConsumerState<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends ConsumerState<DuelScreen>
    with WidgetsBindingObserver {
  static final _digits = [
    FilteringTextInputFormatter.allow(RegExp(r'[1-9]')),
    LengthLimitingTextInputFormatter(4),
  ];

  final _secretController = TextEditingController();
  final _guessController = TextEditingController();

  // WebSocket resources
  MatchConnection? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _clock;
  Timer? _reconnect;
  int _reconnectAttempts = 0;
  bool _connecting = false;
  bool _disposed = false;

  // Match state
  String? _userId;
  String? _winnerUserId;
  String? _outcome;
  DateTime? _nextGuessAt;
  MatchStatus _status = MatchStatus.waiting;
  int _lastSequence = 0;
  int _readyCount = 0;
  String? _currentTurnUserId;
  bool _ownSecretSet = false;
  bool _connected = false;
  bool _sendingSecret = false;
  bool _sendingGuess = false;
  int _secondsRemaining = 0;
  final List<Map<String, dynamic>> _guesses = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_updateCountdown);
    });
    unawaited(_connect(notifyFailure: true));
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _reconnect?.cancel();
    unawaited(_subscription?.cancel());
    unawaited(_channel?.close());
    _secretController.dispose();
    _guessController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_connected) {
      unawaited(_connect());
    }
  }

  Future<void> _connect({bool notifyFailure = false}) async {
    if (_connecting || _disposed || !mounted) return;
    _connecting = true;
    try {
      _userId ??= await _resolveUserId();
      final channel = await ref
          .read(matchRepositoryProvider)
          .connectMatch(widget.matchId);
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
      setState(() => _connected = true);
      _sendSocketMessage({'type': 'resume', 'afterSequence': _lastSequence});
    } on Object catch (error) {
      if (mounted) {
        setState(() => _connected = false);
        if (notifyFailure) showErrorSnackBar(context, error);
      }
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  Future<String?> _resolveUserId() async {
    try {
      final session = await ref.read(authRepositoryProvider).currentSession();
      return session?.userId;
    } on Object {
      return null;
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

  // --------------------------------------------------------- WS frames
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
          _status = MatchStatus.settingSecrets;
        case 'SECRET_SET':
          _readyCount = (payload['readyCount'] as num?)?.toInt() ?? _readyCount;
          if (payload['userId'] == _userId) _ownSecretSet = true;
          _status = MatchStatus.settingSecrets;
        case 'MATCH_STARTED':
          _status = MatchStatus.live;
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
          _status = MatchStatus.finished;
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

  // ------------------------------------------------------------ derived
  int get _ownAttempts =>
      _guesses.where((guess) => guess['userId'] == _userId).length;
  bool get _isMyTurn => _currentTurnUserId == _userId;
  bool get _canGuess =>
      _status == MatchStatus.live &&
      _isMyTurn &&
      _secondsRemaining == 0 &&
      _ownAttempts < 10;

  // -------------------------------------------------------------- sends
  Future<void> _submitSecret() async {
    final secret = _secretController.text;
    if (!_validCode(secret) || _sendingSecret) return;
    setState(() => _sendingSecret = true);
    _send({'type': 'set_secret', 'secret': secret});
    _secretController.clear();
    setState(() => _sendingSecret = false);
  }

  Future<void> _submitGuess() async {
    final guess = _guessController.text;
    if (!_validCode(guess) || !_canGuess || _sendingGuess) return;
    setState(() => _sendingGuess = true);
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

  // -------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    // final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _DuelDotsPainter()),
          ),
          SafeArea(
            child: Column(
              children: [
                _topBar(context),
                Expanded(child: _content(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Row(
        children: [
          NrButton(
            label: '',
            semanticLabel: 'Leave duel',
            icon: Icons.arrow_back_rounded,
            variant: NrButtonVariant.secondary,
            expand: false,
            height: 44,
            onPressed: () => context.pop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'CODE DUEL',
              style: GoogleFonts.nunito(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          _ConnectionBadge(connected: _connected),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
    children: [
      if (widget.roomCode != null && _status == MatchStatus.waiting)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: _InviteCodePanel(code: widget.roomCode!),
        ),
      if (_status == MatchStatus.waiting) _waitingPanel(context),
      if (_status == MatchStatus.settingSecrets) _secretPanel(context),
      if (_status == MatchStatus.live) _livePanel(context),
      if (_status == MatchStatus.finished) _finishedPanel(context),
      if (_status == MatchStatus.live || _status == MatchStatus.finished) ...[
        const SizedBox(height: 22),
        Text(
          'GUESS HISTORY',
          style: _eyebrow(Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        if (_guesses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Guesses appear here as they are submitted.',
              style: GoogleFonts.nunito(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          ..._guesses.reversed.map((guess) => _guessRow(context, guess)),
      ],
    ],
  );

  // ------------------------------------------------------- state panels
  Widget _waitingPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isHost = widget.seat == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Center(
          child: NrMascot(
            pose: NrPose.think,
            size: 140,
            semanticLabel: 'NumRiddle mascot waiting for an opponent',
          ),
        ),
        const SizedBox(height: 14),
        Text(
          isHost ? 'Waiting for opponent' : 'Joining the room',
          textAlign: TextAlign.center,
          style: GoogleFonts.fredoka(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isHost
              ? 'Share the invite code above. The duel starts the moment '
                    'they join.'
              : 'Setting things up. The duel will begin shortly.',
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: colors.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 20),
        const Center(child: NrLoader(size: 90, message: 'Waiting')),
      ],
    );
  }

  Widget _secretPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_ownSecretSet) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: _cardDecoration(context),
        child: Column(
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: _win,
                borderRadius: BorderRadius.circular(26),
                boxShadow: const [
                  BoxShadow(color: Color(0xFF1E7155), offset: Offset(0, 5)),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 48,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Secret locked in',
              style: GoogleFonts.fredoka(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Waiting for your opponent ($_readyCount/2)…',
              style: GoogleFonts.nunito(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final canSubmit = _validCode(_secretController.text) && _connected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Text(
          'Choose your secret',
          style: GoogleFonts.fredoka(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'This is the code your opponent has to crack. Four different '
          'digits from 1 to 9.',
          style: GoogleFonts.nunito(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: colors.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _secretController,
          keyboardType: TextInputType.number,
          inputFormatters: _digits,
          maxLength: 4,
          textAlign: TextAlign.center,
          style: GoogleFonts.fredoka(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            letterSpacing: 8,
          ),
          decoration: InputDecoration(
            hintText: '1234',
            counterText: '',
            hintStyle: GoogleFonts.fredoka(
              fontSize: 32,
              letterSpacing: 8,
              color: colors.onSurfaceVariant.withValues(alpha: 0.35),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        NrButton(
          label: _sendingSecret ? 'Locking in…' : 'Lock in secret',
          icon: Icons.lock_rounded,
          onPressed: canSubmit && !_sendingSecret ? _submitSecret : null,
        ),
      ],
    );
  }

  Widget _livePanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canGuess = _canGuess && !_sendingGuess;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: canGuess
                ? _win.withValues(alpha: 0.14)
                : dark
                ? colors.surfaceContainerHighest
                : const Color(0xFFF3EFE5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: canGuess ? _win : colors.outline,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: canGuess ? _win : _orange,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  canGuess ? Icons.gps_fixed_rounded : Icons.hourglass_top,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isMyTurn
                          ? _secondsRemaining > 0
                                ? 'Your turn in ${_secondsRemaining}s'
                                : 'Your turn'
                          : _secondsRemaining > 0
                          ? 'Opponent’s turn in ${_secondsRemaining}s'
                          : 'Opponent’s turn',
                      style: GoogleFonts.fredoka(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      'A 20-second pause follows every guess.',
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _AttemptsBar(own: _ownAttempts, max: 10),
        const SizedBox(height: 14),
        TextField(
          controller: _guessController,
          enabled: canGuess,
          keyboardType: TextInputType.number,
          inputFormatters: _digits,
          maxLength: 4,
          textAlign: TextAlign.center,
          style: GoogleFonts.fredoka(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: 7,
          ),
          decoration: InputDecoration(
            hintText: '????',
            counterText: '',
            hintStyle: GoogleFonts.fredoka(
              fontSize: 30,
              letterSpacing: 7,
              color: colors.onSurfaceVariant.withValues(alpha: 0.35),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        NrButton(
          label: _sendingGuess ? 'Sending…' : 'Submit guess',
          icon: Icons.send_rounded,
          onPressed:
              _canGuess && !_sendingGuess && _validCode(_guessController.text)
              ? _submitGuess
              : null,
        ),
      ],
    );
  }

  Widget _finishedPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDraw = _outcome == 'DRAW';
    final iWon = !isDraw && _winnerUserId == _userId;
    final accent = isDraw
        ? colors.onSurfaceVariant
        : iWon
        ? _win
        : _loss;
    final pose = isDraw
        ? NrPose.think
        : iWon
        ? NrPose.win
        : NrPose.oops;
    final title = isDraw
        ? 'Draw'
        : iWon
        ? 'You won!'
        : 'Opponent won';
    final subtitle = isDraw
        ? 'Both players used all 10 guesses.'
        : iWon
        ? 'You cracked the code first.'
        : 'They cracked your code first.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Center(
          child: NrMascot(
            pose: pose,
            size: 180,
            semanticLabel: iWon
                ? 'NumRiddle mascot celebrating your win'
                : 'NumRiddle mascot encouraging another try',
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.fredoka(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: accent,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        NrButton(
          label: 'Back to lobby',
          icon: Icons.arrow_back_rounded,
          variant: NrButtonVariant.primary,
          onPressed: () => context.pop(),
        ),
      ],
    );
  }

  // ------------------------------------------------------ invite panel
  Widget _guessRow(BuildContext context, Map<String, dynamic> guess) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final own = guess['userId'] == _userId;
    final exact = (guess['exactCount'] as num?)?.toInt() ?? 0;
    final present = (guess['presentCount'] as num?)?.toInt() ?? 0;
    final surface = dark ? colors.surfaceContainerHighest : Colors.white;
    final outline = dark ? colors.outline : const Color(0xFF20231F);
    final shadow = dark ? const Color(0xFF171A18) : const Color(0xFF20231F);

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: surface,
          border: Border.all(color: outline, width: 2),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: shadow, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                own ? 'YOU' : 'THEM',
                style: GoogleFonts.nunito(
                  color: own ? _win : _orange,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            Expanded(
              child: Text(
                '${guess['guess']}'.split('').join('  '),
                style: GoogleFonts.fredoka(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _CountPill(color: _win, value: exact),
            const SizedBox(width: 8),
            _CountPill(color: _orange, value: present),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ components
class _ConnectionBadge extends StatelessWidget {
  const _ConnectionBadge({required this.connected});
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final color = connected ? _win : _loss;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            connected ? 'LIVE' : 'RECONNECTING',
            style: GoogleFonts.nunito(
              color: color,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteCodePanel extends StatelessWidget {
  const _InviteCodePanel({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF171B20), Color(0xFF2A2140)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x55373531), offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.confirmation_number_rounded,
                color: _amber,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'INVITE CODE',
                style: GoogleFonts.nunito(
                  color: _amber,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: 'Copy invite code',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    showMessageSnackBar(context, 'Invite code copied.');
                  },
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.copy_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < code.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Container(
                    width: 40,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      code[i],
                      style: GoogleFonts.fredoka(
                        color: _amber,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttemptsBar extends StatelessWidget {
  const _AttemptsBar({required this.own, required this.max});
  final int own;
  final int max;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('YOUR ATTEMPTS', style: _eyebrow(colors.onSurfaceVariant)),
            const Spacer(),
            Text(
              '$own / $max',
              style: GoogleFonts.nunito(
                color: _win,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: List.generate(
            max,
            (index) => Expanded(
              child: Container(
                height: 7,
                margin: EdgeInsets.only(right: index == max - 1 ? 0 : 5),
                decoration: BoxDecoration(
                  color: index < own ? _win : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: index < own
                      ? [
                          BoxShadow(
                            color: _win.withValues(alpha: 0.4),
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.color, required this.value});
  final Color color;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      '$value',
      style: GoogleFonts.fredoka(
        color: Colors.white,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

// --------------------------------------------------------------- helpers
TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
  color: color,
  fontSize: 10,
  fontWeight: FontWeight.w900,
  letterSpacing: 0.8,
);

BoxDecoration _cardDecoration(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final colors = Theme.of(context).colorScheme;
  final edge = dark ? colors.outline : _edge;
  return BoxDecoration(
    color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
    border: Border.all(color: edge, width: 2),
    borderRadius: BorderRadius.circular(24),
    boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
  );
}

class _DuelDotsPainter extends CustomPainter {
  const _DuelDotsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x1B514C42);
    for (double x = 2; x < size.width; x += 22) {
      for (double y = 2; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DuelDotsPainter oldDelegate) => false;
}
