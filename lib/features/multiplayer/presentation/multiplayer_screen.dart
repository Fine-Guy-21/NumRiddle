import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:numriddle/features/multiplayer/domain/repositories/match_repository.dart';
import 'package:numriddle/features/multiplayer/presentation/duel_screen.dart';
import 'package:numriddle/core/widgets/failure_snackbar.dart';

class MultiplayerScreen extends StatefulWidget {
  const MultiplayerScreen({required this.repository, super.key});

  final MatchRepository repository;

  @override
  State<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends State<MultiplayerScreen> {
  final _roomCode = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _roomCode.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    await _run(() async {
      final result = await widget.repository.createRoom();
      await _openMatch(
        matchId: result.matchId,
        seat: 0,
        roomCode: result.roomCode,
      );
    });
  }

  Future<void> _joinRoom() async {
    await _run(() async {
      final matchId = await widget.repository.joinRoom(_roomCode.text);
      await _openMatch(matchId: matchId, seat: 1);
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
    });
    try {
      await action();
    } on Object catch (error) {
      if (mounted) showFailureSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openMatch({
    required String matchId,
    required int seat,
    String? roomCode,
  }) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => DuelScreen(
          repository: widget.repository,
          matchId: matchId,
          seat: seat,
          roomCode: roomCode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Logic Guess duel')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFF202521),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 17),
                    Text(
                      'Set a code.\nCrack theirs.',
                      style: GoogleFonts.fredoka(
                        fontSize: 40,
                        height: 0.98,
                        color: const Color(0xFFFBF8F1),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Each player chooses a secret 4-digit code for the other. Take turns guessing; the first to solve wins.',
                      style: const TextStyle(
                        color: Color(0xFFB4B8B2),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'CREATE A PRIVATE ROOM',
                style: _eyebrow(colors.onSurfaceVariant),
              ),
              const SizedBox(height: 9),
              FilledButton.icon(
                onPressed: _loading ? null : _createRoom,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create invite room'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: const Color(0xFFED713E),
                  foregroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 25),
              Text('JOIN A ROOM', style: _eyebrow(colors.onSurfaceVariant)),
              const SizedBox(height: 9),
              TextField(
                controller: _roomCode,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Room code',
                  hintText: 'e.g. 7K2P9Q',
                  counterText: '',
                  prefixIcon: const Icon(Icons.tag_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                onChanged: (value) {
                  final normalized = value.toUpperCase().replaceAll(
                    RegExp('[^A-HJ-NP-Z2-9]'),
                    '',
                  );
                  if (normalized != value) {
                    _roomCode.value = TextEditingValue(
                      text: normalized,
                      selection: TextSelection.collapsed(
                        offset: normalized.length,
                      ),
                    );
                  }
                  setState(() {});
                },
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: !_loading && _roomCode.text.length == 6
                    ? _joinRoom
                    : null,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Join with code'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
              if (_loading) ...[
                const SizedBox(height: 16),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.7,
    color: color,
  );
}
