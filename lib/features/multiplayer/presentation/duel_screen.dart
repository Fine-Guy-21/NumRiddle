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
import 'package:numriddle/core/widgets/dialogs/nr_confirmation_dialog.dart';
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
  bool _timeoutRequestPending = false;
  bool _opponentLeft = false;
  bool _allowPop = false;
  bool _leaveDialogOpen = false;
  bool _leaving = false;
  bool _rematching = false;
  int _secondsRemaining = 0;
  late int _seat;
  String? _myName;
  String? _opponentName;
  bool _historyMine = true;
  final List<Map<String, dynamic>> _guesses = [];

  @override
  void initState() {
    super.initState();
    _seat = widget.seat;
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(_updateCountdown);
      _maybeExpireTurn();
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
    _timeoutRequestPending = false;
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
          if (decoded['code'] == 'turn_expired') break;
          if (mounted) {
            showMessageSnackBar(context, _messageFor(decoded['code']));
          }
        case 'turn_timeout_result':
          if (decoded['result'] == 'not_expired') {
            final remainingMs = (decoded['remainingMs'] as num?)?.toInt();
            if (remainingMs != null && mounted) {
              setState(() {
                _nextGuessAt = DateTime.now().add(
                  Duration(milliseconds: remainingMs),
                );
                _updateCountdown();
                _timeoutRequestPending = false;
              });
            } else {
              _timeoutRequestPending = false;
            }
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
        case 'ROOM_CREATED':
          _captureName(payload);
        case 'PLAYER_JOINED':
          _captureName(payload);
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
          _timeoutRequestPending = false;
        case 'TURN_TIMED_OUT':
          _currentTurnUserId = payload['nextTurnUserId'] as String?;
          _nextGuessAt = DateTime.tryParse(
            payload['nextGuessAt'] as String? ?? '',
          );
          _timeoutRequestPending = false;
        case 'MATCH_FINISHED':
          _status = MatchStatus.finished;
          _winnerUserId = payload['winnerUserId'] as String?;
          _outcome = payload['outcome'] as String?;
          _nextGuessAt = null;
          _timeoutRequestPending = false;
        case 'PLAYER_LEFT':
          if (payload['userId'] != _userId) {
            _opponentLeft = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                showMessageSnackBar(context, 'Your opponent left the room.');
              }
            });
          }
        case 'HOST_CHANGED':
          if (payload['hostUserId'] == _userId) {
            _seat = (payload['seat'] as num?)?.toInt() ?? 0;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                showMessageSnackBar(context, 'You are now the host.');
              }
            });
          }
        case 'REMATCH_STARTED':
          _resetForRematchState();
        case 'ROOM_DISCARDED':
          if (payload['userId'] != _userId) {
            _status = MatchStatus.cancelled;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                showMessageSnackBar(
                  context,
                  'The host left, so the room was discarded.',
                );
                _allowPop = true;
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(RouteNames.multiplayerPath);
                }
              }
            });
          }
      }
      _updateCountdown();
    });
    _maybeExpireTurn();
  }

  void _captureName(Map<String, dynamic> payload) {
    final userId = payload['userId'];
    final name = payload['displayName'];
    if (userId is! String || name is! String) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    if (userId == _userId) {
      _myName = trimmed;
    } else {
      _opponentName = trimmed;
    }
  }

  void _resetForRematchState() {
    _status = MatchStatus.settingSecrets;
    _guesses.clear();
    _ownSecretSet = false;
    _readyCount = 0;
    _winnerUserId = null;
    _outcome = null;
    _currentTurnUserId = null;
    _nextGuessAt = null;
    _opponentLeft = false;
    _timeoutRequestPending = false;
    _secondsRemaining = 0;
    _historyMine = true;
    _secretController.clear();
    _guessController.clear();
  }

  void _updateCountdown() {
    final milliseconds =
        _nextGuessAt?.difference(DateTime.now()).inMilliseconds ?? 0;
    _secondsRemaining = milliseconds > 0 ? (milliseconds / 1000).ceil() : 0;
  }

  void _maybeExpireTurn() {
    if (_status != MatchStatus.live ||
        _nextGuessAt == null ||
        _secondsRemaining > 0 ||
        !_connected ||
        _timeoutRequestPending) {
      return;
    }
    _timeoutRequestPending = true;
    _sendSocketMessage({'type': 'turn_timeout'});
  }

  // ------------------------------------------------------------ derived
  int get _ownAttempts =>
      _guesses.where((guess) => guess['userId'] == _userId).length;
  bool get _isMyTurn => _currentTurnUserId == _userId;
  bool get _canGuess =>
      _status == MatchStatus.live &&
      _isMyTurn &&
      _secondsRemaining > 0 &&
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

  void _addSecretDigit(int digit) {
    final secret = _secretController.text;
    if (secret.length >= 4 || secret.contains('$digit')) return;
    setState(() => _secretController.text = '$secret$digit');
  }

  void _removeSecretDigit() {
    final secret = _secretController.text;
    if (secret.isEmpty) return;
    setState(
      () => _secretController.text = secret.substring(0, secret.length - 1),
    );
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
    'turn_expired' => 'Time ran out. The turn has passed.',
    'not_your_turn' => 'It is the other player’s turn.',
    'secret_already_set' => 'Your secret is already locked in.',
    'secret_selection_closed' => 'Secret selection has ended.',
    'attempts_exhausted' => 'You have used all 10 guesses.',
    'match_not_live' => 'This match is no longer active.',
    _ => 'The match could not accept that action. Reconnecting may help.',
  };

  // -------------------------------------------------------------- leave
  Future<void> _startRematch() async {
    if (_rematching || _leaving || !mounted) return;
    setState(() => _rematching = true);
    try {
      await ref.read(matchRepositoryProvider).rematch(widget.matchId);
      if (!mounted) return;
      setState(_resetForRematchState);
    } on Object catch (error) {
      if (mounted) showErrorSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _rematching = false);
    }
  }

  Future<void> _confirmLeave() async {
    if (_leaveDialogOpen || _allowPop || _leaving || !mounted) return;
    final isHost = _seat == 0;
    final hasOpponent = _status != MatchStatus.waiting;
    final String body;
    final String confirmLabel;
    if (isHost && !hasOpponent) {
      body =
          'You are the host. Leaving now will discard this room and its '
          'invite code will stop working.';
      confirmLabel = 'Leave & discard';
    } else if (isHost) {
      body =
          'You are the host. Your opponent will be promoted to host and the '
          'room will stay open.';
      confirmLabel = 'Leave room';
    } else if (_status == MatchStatus.finished) {
      body = 'Return to the lobby.';
      confirmLabel = 'Leave room';
    } else {
      body =
          'If you leave now, you will not be able to rejoin this duel. The '
          'host will stay in the room.';
      confirmLabel = 'Leave room';
    }

    _leaveDialogOpen = true;
    try {
      final shouldLeave = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0x99171A18),
        builder: (_) => NrConfirmationDialog(
          title: 'Leave room?',
          content: Text(
            body,
            textAlign: TextAlign.center,
            style: GoogleFonts.nunito(
              fontSize: 13.5,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          confirmLabel: confirmLabel,
          cancelLabel: 'Stay here',
          confirmIcon: Icons.logout_outlined,
          mascotLabel: 'NumRiddle mascot waving goodbye',
        ),
      );
      if (shouldLeave != true || !mounted) return;
      setState(() => _leaving = true);
      try {
        await ref.read(matchRepositoryProvider).leaveMatch(widget.matchId);
      } on Object catch (error) {
        if (mounted) {
          showErrorSnackBar(context, error);
          setState(() => _leaving = false);
        }
        return;
      }
      if (!mounted) return;
      setState(() => _allowPop = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RouteNames.multiplayerPath);
        }
      });
    } finally {
      _leaveDialogOpen = false;
    }
  }

  // -------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    // final colors = Theme.of(context).colorScheme;
    return PopScope<void>(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave());
      },
      child: Scaffold(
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
            onPressed: _leaving ? null : () => unawaited(_confirmLeave()),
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
      if (_opponentLeft)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _loss.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _loss, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(Icons.person_off_rounded, color: _loss, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your opponent left the room.',
                    style: GoogleFonts.nunito(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
        _HistoryTabs(
          mineLabel: _myName ?? 'You',
          opponentLabel: _opponentName ?? 'Opponent',
          mineSelected: _historyMine,
          onSelect: (mine) => setState(() => _historyMine = mine),
        ),
        const SizedBox(height: 10),
        ..._filteredGuesses(context),
      ],
    ],
  );

  List<Widget> _filteredGuesses(BuildContext context) {
    final filtered = _guesses
        .where((guess) => (guess['userId'] == _userId) == _historyMine)
        .toList();
    if (filtered.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            _historyMine
                ? 'Your guesses will appear here.'
                : 'Opponent guesses will appear here.',
            style: GoogleFonts.nunito(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ];
    }
    return filtered.reversed.map((guess) => _guessRow(context, guess)).toList();
  }

  // ------------------------------------------------------- state panels
  Widget _waitingPanel(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isHost = _seat == 0;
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
        const SizedBox(height: 14),
        Container(
          height: 62,
          alignment: Alignment.center,
          decoration: _cardDecoration(context),
          child: Text(
            _secretController.text.split('').join('  ').padRight(10, '·'),
            textAlign: TextAlign.center,
            style: GoogleFonts.fredoka(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: 4,
              color: colors.onSurface,
            ),
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 9,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 7,
            crossAxisSpacing: 8,
            mainAxisExtent: 52,
          ),
          itemBuilder: (context, index) {
            final digit = index + 1;
            final disabled =
                _secretController.text.length == 4 ||
                _secretController.text.contains('$digit');
            return NrButton(
              label: '$digit',
              mono: true,
              variant: NrButtonVariant.secondary,
              height: 48,
              onPressed: disabled ? null : () => _addSecretDigit(digit),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 88,
              child: NrButton(
                label: '',
                semanticLabel: 'Backspace',
                icon: Icons.backspace_outlined,
                variant: NrButtonVariant.secondary,
                height: 48,
                onPressed: _secretController.text.isEmpty
                    ? null
                    : _removeSecretDigit,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Choose four different digits',
                textAlign: TextAlign.center,
                style: GoogleFonts.nunito(
                  color: colors.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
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
                          ? 'Your turn · ${_secondsRemaining}s left'
                          : 'Opponent’s turn · ${_secondsRemaining}s left',
                      style: GoogleFonts.fredoka(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      'Guess any time during your 30s turn. When time runs '
                      'out, the turn passes automatically.',
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (_secondsRemaining > 0) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (_secondsRemaining / 30).clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor: colors.outline.withValues(
                            alpha: 0.3,
                          ),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _isMyTurn ? _win : _orange,
                          ),
                        ),
                      ),
                    ],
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
        : _outcome == 'TIMEOUT'
        ? iWon
              ? 'Your opponent ran out of time.'
              : 'You ran out of time.'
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
          label: _rematching ? 'Opening the room…' : 'Back to room',
          icon: Icons.refresh_rounded,
          variant: NrButtonVariant.success,
          onPressed: _rematching || _leaving
              ? null
              : () => unawaited(_startRematch()),
        ),
        const SizedBox(height: 10),
        NrButton(
          label: 'Back to lobby',
          icon: Icons.arrow_back_rounded,
          variant: NrButtonVariant.secondary,
          onPressed: _leaving || _rematching
              ? null
              : () => unawaited(_confirmLeave()),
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
class _HistoryTabs extends StatelessWidget {
  const _HistoryTabs({
    required this.mineLabel,
    required this.opponentLabel,
    required this.mineSelected,
    required this.onSelect,
  });

  final String mineLabel;
  final String opponentLabel;
  final bool mineSelected;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: _HistoryTab(
              label: mineLabel,
              selected: mineSelected,
              color: _win,
              onTap: () => onSelect(true),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _HistoryTab(
              label: opponentLabel,
              selected: !mineSelected,
              color: _orange,
              onTap: () => onSelect(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.nunito(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: selected ? Colors.white : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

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
