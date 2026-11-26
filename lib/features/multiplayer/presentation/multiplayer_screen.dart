import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';

class MultiplayerScreen extends StatefulWidget {
  const MultiplayerScreen({required this.mode, super.key});

  final FeedbackMode mode;

  @override
  State<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends State<MultiplayerScreen> {
  final _roomCode = TextEditingController();
  bool _privateRoom = false;

  @override
  void dispose() {
    _roomCode.dispose();
    super.dispose();
  }

  void _offlineNotice() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Multiplayer needs a game server connection.'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Code duel')),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF593C2E),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'SERVER OFFLINE',
                        style: GoogleFonts.nunito(
                          color: const Color(0xFFFFBE83),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 17),
                    Text(
                      'Out-think\neach other.',
                      style: GoogleFonts.fredoka(
                        fontSize: 40,
                        height: 0.98,
                        color: const Color(0xFFFBF8F1),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${widget.mode.label} clues. Set a secret code for your opponent, then race to crack theirs first.',
                      style: TextStyle(color: Color(0xFFB4B8B2), height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text('HOST A ROOM', style: _eyebrow(colors.onSurfaceVariant)),
              const SizedBox(height: 9),
              Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: SwitchListTile(
                  value: _privateRoom,
                  onChanged: (value) => setState(() => _privateRoom = value),
                  secondary: const Icon(Icons.visibility_outlined),
                  title: const Text('Private room'),
                  subtitle: Text(
                    _privateRoom
                        ? 'Invite by room code'
                        : 'Visible in open rooms',
                  ),
                ),
              ),
              const SizedBox(height: 11),
              FilledButton.icon(
                onPressed: _offlineNotice,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create room'),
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
                    RegExp('[^A-Z0-9]'),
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
                onPressed: _roomCode.text.length == 6 ? _offlineNotice : null,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Join with code'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
              const SizedBox(height: 23),
              Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Room creation and live matches need a multiplayer server. This screen is ready for that connection.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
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
