import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:numriddle/app/theme/numriddle_widgets.dart';
import 'package:numriddle/core/widgets/failure_snackbar.dart';
import 'package:numriddle/features/multiplayer/data/multiplayer_api.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';
import 'package:numriddle/shared/domain/game_record.dart';

const _ink = Color(0xFF171A18);
const _logic = Color(0xFF4F6FE8);
const _colorMatch = Color(0xFFD8478F);
const _win = Color(0xFF2E9F78);
const _loss = Color(0xFFF0564A);
const _orange = Color(0xFFEF7045);
const _gold = Color(0xFFF5B521);
const _edge = Color(0xFFE5DDC9);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.records,
    this.api,
    this.fallbackAvatarUrl,
    this.onLogout,
    super.key,
  });

  final List<GameRecord> records;
  final MultiplayerApi? api;
  final String? fallbackAvatarUrl;
  final Future<void> Function()? onLogout;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _displayNameKey = 'numriddle.profile.display_name.v1';
  static const _avatarBytesKey = 'numriddle.profile.avatar_bytes.v1';
  final _nameController = TextEditingController();
  final _picker = ImagePicker();
  Map<String, dynamic>? _profile;
  Uint8List? _avatarBytes;
  bool _loading = true;
  bool _editing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      _avatarBytes = null;
      _loading = true;
      unawaited(_loadProfile());
    }
  }

  Future<void> _loadProfile() async {
    try {
      final Map<String, dynamic> profile;
      if (widget.api case final api?) {
        profile = await api.getProfile();
      } else {
        final preferences = await SharedPreferences.getInstance();
        final savedAvatar = preferences.getString(_avatarBytesKey);
        if (savedAvatar != null) {
          try {
            _avatarBytes = base64Decode(savedAvatar);
          } on FormatException {
            await preferences.remove(_avatarBytesKey);
          }
        }
        profile = {
          'displayName': preferences.getString(_displayNameKey),
          'identities': const <Object>[],
        };
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _nameController.text = profile['displayName'] as String? ?? '';
        _loading = false;
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() => _loading = false);
        showFailureSnackBar(context, error);
      }
    }
  }

  Future<void> _saveProfile() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || name.length > 32) {
      showMessageSnackBar(context, 'Use a name between 1 and 32 characters.');
      return;
    }
    setState(() => _busy = true);
    try {
      final Map<String, dynamic> profile;
      if (widget.api case final api?) {
        profile = await api.updateProfile(name);
      } else {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(_displayNameKey, name);
        profile = {...?_profile, 'displayName': name};
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _editing = false;
      });
    } on Object catch (error) {
      if (mounted) showFailureSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickAvatar() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 768,
      maxHeight: 768,
      imageQuality: 82,
    );
    if (image == null || !mounted) return;
    final extension = image.name.split('.').last.toLowerCase();
    final contentType =
        image.mimeType ??
        switch (extension) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'webp' => 'image/webp',
          _ => null,
        };
    if (contentType == null ||
        !const {
          'image/jpeg',
          'image/png',
          'image/webp',
        }.contains(contentType)) {
      showMessageSnackBar(context, 'Choose a JPEG, PNG, or WebP image.');
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = await image.readAsBytes();
      if (widget.api case final api?) {
        await api.uploadAvatar(bytes, contentType);
        final profile = await api.getProfile();
        if (mounted) setState(() => _profile = profile);
      } else {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(_avatarBytesKey, base64Encode(bytes));
        if (mounted) setState(() => _avatarBytes = bytes);
      }
    } on Object catch (error) {
      if (mounted) showFailureSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x99171A18),
      builder: (context) => const _LogoutDialog(),
    );
    if (shouldLogout != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.onLogout?.call();
    } on Object catch (error) {
      if (mounted) showFailureSnackBar(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final records = widget.records;
    final ordered = _ordered(records);
    final wins = records.where((record) => record.won).length;
    final losses = records.length - wins;
    final rate = records.isEmpty ? 0 : (100 * wins / records.length).round();
    final attempts = records.fold<int>(
      0,
      (sum, record) => sum + record.attempts,
    );
    final averageAttempts = records.isEmpty
        ? '--'
        : (attempts / records.length).toStringAsFixed(1);
    final logicRecords = records
        .where((record) => record.mode == FeedbackMode.logicGuess)
        .toList();
    final colorRecords = records
        .where((record) => record.mode == FeedbackMode.colorMatch)
        .toList();

    return Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _StatsGridPainter())),
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            _profileHeader(context),
            const SizedBox(height: 24),
            Text('YOUR STATS', style: _eyebrow(_logic)),
            const SizedBox(height: 10),
            _StatsHero(
              rate: rate,
              wins: wins,
              losses: losses,
              currentStreak: _currentStreak(ordered),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    'GAMES',
                    '${records.length}',
                    _logic,
                    Icons.grid_view_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Metric('WINS', '$wins', _win, Icons.check_rounded),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Metric(
                    'LOSSES',
                    '$losses',
                    _loss,
                    Icons.close_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Metric(
                    'AVG TRIES',
                    averageAttempts,
                    _orange,
                    Icons.tag_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _TimePanel(
              fastest: _fastestWin(records),
              average: _averageTime(records),
              logicGames: logicRecords.length,
              colorGames: colorRecords.length,
            ),
            const SizedBox(height: 22),
            Text('MODE BREAKDOWN', style: _eyebrow(colors.onSurfaceVariant)),
            const SizedBox(height: 9),
            _ModeBreakdown(
              mode: FeedbackMode.logicGuess,
              records: logicRecords,
            ),
            const SizedBox(height: 10),
            _ModeBreakdown(
              mode: FeedbackMode.colorMatch,
              records: colorRecords,
            ),
            const SizedBox(height: 22),
            Text('RECENT ROUNDS', style: _eyebrow(colors.onSurfaceVariant)),
            const SizedBox(height: 7),
            if (ordered.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _cardDecoration(context),
                child: Text(
                  'Your completed rounds will show up here.',
                  style: GoogleFonts.nunito(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              ...ordered.take(5).map(_RecentRound.new),
            if (widget.onLogout != null) ...[
              const SizedBox(height: 26),
              _LogoutButton(
                onPressed: (_loading || _busy) ? null : _confirmLogout,
              ),
            ],
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------ profile header
  Widget _profileHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final profile = _profile;
    final avatarUrl =
        profile?['avatarUrl'] as String? ?? widget.fallbackAvatarUrl;
    final displayName = profile?['displayName'] as String?;
    final shownName = displayName?.isNotEmpty == true
        ? displayName!
        : 'NumRiddle player';
    final locked = _loading || _busy;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            _avatar(avatarUrl, colors),
            if (_busy)
              const SizedBox.square(
                dimension: 120,
                child: CircularProgressIndicator(strokeWidth: 4),
              ),
            Positioned(
              right: 0,
              bottom: 2,
              child: _cameraBadge(colors, locked),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_editing)
          Row(
            children: [
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _nameController,
                  maxLength: 32,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _saveProfile(),
                  decoration: const InputDecoration(
                    hintText: 'Display name',
                    counterText: '',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: 'Save name',
                onPressed: _busy ? null : _saveProfile,
                icon: const Icon(Icons.check_rounded),
              ),
              IconButton(
                tooltip: 'Cancel',
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _editing = false;
                        _nameController.text = displayName ?? '';
                      }),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          )
        else
          Opacity(
            opacity: _loading ? .4 : 1,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    shownName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.fredoka(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Edit name',
                  visualDensity: VisualDensity.compact,
                  onPressed: locked
                      ? null
                      : () => setState(() => _editing = true),
                  icon: const Icon(Icons.edit_rounded, size: 20),
                ),
              ],
            ),
          ),
        Text(
          'Codebreaker',
          style: GoogleFonts.nunito(
            color: colors.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _cameraBadge(ColorScheme colors, bool disabled) => Semantics(
    button: true,
    enabled: !disabled,
    label: 'Change profile photo',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: disabled ? null : _pickAvatar,
      child: Opacity(
        opacity: disabled ? .5 : 1,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFFED713E), Color(0xFFFFB15C)],
            ),
            border: Border.all(color: colors.surface, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0xFFA9471F), offset: Offset(0, 3)),
            ],
          ),
          child: const Icon(Icons.camera_alt_rounded, size: 19, color: _ink),
        ),
      ),
    ),
  );

  Widget _avatar(String? url, ColorScheme colors) {
    // No photo yet: show the mascot instead of a grey person icon.
    final fallback = ColoredBox(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Image.asset('assets/mascot/mascot_wave.png'),
      ),
    );
    final Widget image = _avatarBytes != null
        ? Image.memory(_avatarBytes!, fit: BoxFit.cover)
        : url == null
        ? fallback
        : Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_orange, Color(0xFFFFB15C)],
        ),
      ),
      child: SizedBox.square(dimension: 112, child: ClipOval(child: image)),
    );
  }
}

class _LogoutButton extends StatefulWidget {
  const _LogoutButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  State<_LogoutButton> createState() => _LogoutButtonState();
}

class _LogoutButtonState extends State<_LogoutButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = widget.onPressed != null;
    final fill = dark ? const Color(0xFF3A2321) : const Color(0xFFFFEDE9);
    final edge = dark ? const Color(0xFF6A3631) : const Color(0xFFF4BDB5);
    final label = dark ? const Color(0xFFFFB4AB) : const Color(0xFFB3392F);
    final sub = dark ? const Color(0xFFD9A39D) : const Color(0xFF9A5A53);
    final depth = _pressed ? 0.0 : 4.0;

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Log out and clear local account data.',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: () => _set(false),
        onTap: widget.onPressed,
        child: Opacity(
          opacity: enabled ? 1 : .5,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, 4 - depth, 0),
              padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
              decoration: BoxDecoration(
                color: fill,
                border: Border.all(color: edge, width: 2),
                borderRadius: BorderRadius.circular(23),
                boxShadow: [BoxShadow(color: edge, offset: Offset(0, depth))],
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _loss,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xFFB23A30),
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Transform.rotate(
                      angle: -.06,
                      child: const Icon(
                        Icons.logout_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Log out',
                          style: GoogleFonts.fredoka(
                            color: label,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          'Local account data will be cleared',
                          style: GoogleFonts.nunito(
                            color: sub,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: label, size: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final edge = dark ? colors.outline : _edge;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      // Extra top room so the mascot can sit above the card.
      insetPadding: const EdgeInsets.fromLTRB(20, 80, 20, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                color: dark
                    ? colors.surfaceContainerHighest
                    : const Color(0xFFFFFEFA),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: edge, width: 2),
                boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 5))],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 68, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Log out?',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fredoka(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Account data and game history will be removed from this device. Successfully synced history will remain in your account.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.nunito(
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: _DialogButton(
                            label: 'Cancel',
                            fill: colors.surface,
                            edge: edge,
                            border: edge,
                            foreground: colors.onSurface,
                            onTap: () => Navigator.pop(context, false),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _DialogButton(
                            label: 'Log out',
                            fill: _loss,
                            edge: const Color(0xFFB23A30),
                            foreground: Colors.white,
                            icon: Icons.logout_outlined,
                            onTap: () => Navigator.pop(context, true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Mascot waving goodbye over the top edge.
            Positioned(
              top: -70,
              left: 0,
              right: 0,
              child: Center(
                child: NrMascot(
                  pose: NrPose.wave,
                  size: 128,
                  semanticLabel: 'NumRiddle mascot waving goodbye',
                ),
              ),
            ),
            // Close button, top right. Same result as Cancel.
            Positioned(
              top: 6,
              right: 6,
              child: Semantics(
                button: true,
                label: 'Close',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(context, false),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: edge, width: 2),
                          boxShadow: [
                            BoxShadow(color: edge, offset: const Offset(0, 3)),
                          ],
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 22,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tactile 3D dialog button, same press behaviour as the game buttons.
class _DialogButton extends StatefulWidget {
  const _DialogButton({
    required this.label,
    required this.fill,
    required this.edge,
    required this.foreground,
    required this.onTap,
    this.icon,
    this.border,
  });

  final String label;
  final IconData? icon;
  final Color fill;
  final Color edge;
  final Color foreground;
  final Color? border;
  final VoidCallback onTap;

  @override
  State<_DialogButton> createState() => _DialogButtonState();
}

class _DialogButtonState extends State<_DialogButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final dy = _down ? 3.0 : 0.0;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: AnimatedContainer(
            duration: Duration(milliseconds: reduce ? 0 : 80),
            height: 54,
            transform: Matrix4.translationValues(0, dy, 0),
            decoration: BoxDecoration(
              color: widget.fill,
              borderRadius: BorderRadius.circular(18),
              border: widget.border == null
                  ? null
                  : Border.all(color: widget.border!, width: 2),
              boxShadow: [
                BoxShadow(color: widget.edge, offset: Offset(0, 4 - dy)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: widget.foreground, size: 22),
                  const SizedBox(width: 8),
                ],
                Text(
                  widget.label,
                  style: GoogleFonts.fredoka(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: widget.foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsHero extends StatelessWidget {
  const _StatsHero({
    required this.rate,
    required this.wins,
    required this.losses,
    required this.currentStreak,
  });
  final int rate;
  final int wins;
  final int losses;
  final int currentStreak;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final ringSize = (width * .34).clamp(112.0, 164.0);
      final mascotSize = (width * .26).clamp(88.0, 136.0);
      final copyLeft = ringSize + 25;
      final copyWidth = width - copyLeft - mascotSize * .82 - 18;
      return Container(
        height: 226,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF171B20), Color(0xFF222436), Color(0xFF373139)],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [
            BoxShadow(color: Color(0x55373531), offset: Offset(0, 7)),
          ],
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _HeroGridPainter()),
            ),
            Positioned(
              left: 18,
              top: (226 - ringSize) / 2,
              child: SizedBox.square(
                dimension: ringSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.square(
                      dimension: ringSize,
                      child: CircularProgressIndicator(
                        value: rate / 100,
                        strokeWidth: 13,
                        backgroundColor: const Color(0xFF41464C),
                        color: const Color(0xFF4BC394),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$rate%',
                          style: GoogleFonts.fredoka(
                            color: const Color(0xFFFFF9F0),
                            fontSize: ringSize * .23,
                            height: 1,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'WIN RATE',
                          style: GoogleFonts.nunito(
                            color: const Color(0xFFAEB4B0),
                            fontSize: ringSize * .092,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: copyLeft,
              top: 54,
              width: copyWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sharp\nstreak!',
                    style: GoogleFonts.fredoka(
                      color: const Color(0xFFFFF9F0),
                      fontSize: width < 390 ? 26 : 30,
                      height: 1.02,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$wins wins, $losses losses',
                    maxLines: 2,
                    style: GoogleFonts.nunito(
                      color: const Color(0xFFC5C7C4),
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 3,
              bottom: -3,
              child: NrMascot(
                pose: NrPose.win,
                size: mascotSize,
                semanticLabel: 'NumRiddle mascot celebrating your stats',
              ),
            ),
            Positioned(
              left: 20,
              bottom: 12,
              child: Text(
                currentStreak == 0
                    ? 'Start a streak with your next win'
                    : 'Current streak: $currentStreak',
                style: GoogleFonts.nunito(
                  color: const Color(0xFFFFB15C),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.color, this.icon);
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: 116,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      decoration: _cardDecoration(context),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: Colors.white, size: 25),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.fredoka(
              color: colors.onSurface,
              fontSize: 27,
              height: 1,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            style: GoogleFonts.nunito(
              color: colors.onSurfaceVariant,
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimePanel extends StatelessWidget {
  const _TimePanel({
    required this.fastest,
    required this.average,
    required this.logicGames,
    required this.colorGames,
  });
  final String fastest;
  final String average;
  final int logicGames;
  final int colorGames;

  @override
  Widget build(BuildContext context) {
    final total = logicGames + colorGames;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context, radius: 26),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _gold,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.star_rounded, color: _ink, size: 32),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FASTEST WIN',
                      style: _eyebrow(
                        Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      fastest,
                      style: GoogleFonts.fredoka(
                        fontSize: 29,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'AVG TIME',
                    style: _eyebrow(
                      Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    average,
                    style: GoogleFonts.fredoka(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 13,
              child: total == 0
                  ? ColoredBox(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.outline
                          : const Color(0xFFE9E6DE),
                    )
                  : Row(
                      children: [
                        if (logicGames > 0)
                          Expanded(
                            flex: logicGames,
                            child: const ColoredBox(color: _logic),
                          ),
                        if (colorGames > 0)
                          Expanded(
                            flex: colorGames,
                            child: const ColoredBox(color: _colorMatch),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _legend(_logic, 'Logic Guess', logicGames)),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _legend(_colorMatch, 'Color Match', colorGames),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _legend(Color color, String label, int count) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
    const SizedBox(width: 6),
    Flexible(
      child: Text(
        '$label $count',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.nunito(fontSize: 12, fontWeight: FontWeight.w900),
      ),
    ),
  ],
);

class _ModeBreakdown extends StatelessWidget {
  const _ModeBreakdown({required this.mode, required this.records});
  final FeedbackMode mode;
  final List<GameRecord> records;

  @override
  Widget build(BuildContext context) {
    final color = mode == FeedbackMode.logicGuess ? _logic : _colorMatch;
    final wins = records.where((record) => record.won).length;
    final losses = records.length - wins;
    final attempts = records.fold<int>(
      0,
      (sum, record) => sum + record.attempts,
    );
    final averageAttempts = records.isEmpty
        ? '--'
        : (attempts / records.length).toStringAsFixed(1);
    final ordered = _ordered(records);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(context),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  mode.label,
                  style: GoogleFonts.fredoka(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${records.length} ${records.length == 1 ? 'round' : 'rounds'}',
                style: GoogleFonts.nunito(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 21, top: 1, bottom: 14),
              child: Text(
                'Win streak   Current ${_currentStreak(ordered)}  ·  Best ${_bestStreak(ordered)}',
                style: GoogleFonts.nunito(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(child: _modeValue(context, 'ATTEMPTS', '$attempts')),
              Expanded(child: _modeValue(context, 'WINS', '$wins')),
              Expanded(child: _modeValue(context, 'LOSSES', '$losses')),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _modeValue(context, 'FASTEST', _fastestWin(records)),
              ),
              Expanded(
                child: _modeValue(context, 'AVG TIME', _averageTime(records)),
              ),
              Expanded(
                child: _modeValue(context, 'AVG TRIES', averageAttempts),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _modeValue(BuildContext context, String label, String value) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      label,
      maxLines: 1,
      style: GoogleFonts.nunito(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 9,
        fontWeight: FontWeight.w900,
      ),
    ),
    const SizedBox(height: 2),
    Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.fredoka(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
  ],
);

class _RecentRound extends StatelessWidget {
  const _RecentRound(this.record);
  final GameRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final modeColor = record.mode == FeedbackMode.logicGuess
        ? _logic
        : _colorMatch;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: record.won
                  ? _win
                  : dark
                  ? colors.surfaceContainerHighest
                  : const Color(0xFFE3E7F1),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: record.won
                      ? const Color(0xFF1E7155)
                      : dark
                      ? colors.outline
                      : const Color(0xFF7C8CB1),
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              record.won ? Icons.check_rounded : Icons.close_rounded,
              color: record.won ? Colors.white : colors.onSurface,
              size: 32,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: modeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        record.mode.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.fredoka(
                          color: colors.onSurface,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '${record.attempts} attempts · ${_time(record.duration.inSeconds)}',
                  style: GoogleFonts.nunito(
                    color: colors.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            decoration: BoxDecoration(
              color: record.won
                  ? dark
                        ? const Color(0xFF245B48)
                        : const Color(0xFFDCEFE2)
                  : dark
                  ? colors.surfaceContainerHighest
                  : const Color(0xFFF1EDE2),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              record.won ? 'WIN' : 'LOSS',
              style: GoogleFonts.nunito(
                color: record.won ? colors.onSurface : colors.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<GameRecord> _ordered(List<GameRecord> records) =>
    records.toList()
      ..sort((first, second) => second.finishedAt.compareTo(first.finishedAt));

int _currentStreak(List<GameRecord> newestFirst) {
  var streak = 0;
  for (final record in newestFirst) {
    if (!record.won) break;
    streak++;
  }
  return streak;
}

int _bestStreak(List<GameRecord> newestFirst) {
  var streak = 0;
  var best = 0;
  for (final record in newestFirst.reversed) {
    streak = record.won ? streak + 1 : 0;
    if (streak > best) best = streak;
  }
  return best;
}

String _fastestWin(List<GameRecord> records) {
  final wins = records.where((record) => record.won).toList();
  if (wins.isEmpty) return '--:--';
  final seconds = wins
      .map((record) => record.duration.inSeconds)
      .reduce((first, second) => first < second ? first : second);
  return _time(seconds);
}

String _averageTime(List<GameRecord> records) {
  if (records.isEmpty) return '--:--';
  final seconds = records.fold<int>(
    0,
    (total, record) => total + record.duration.inSeconds,
  );
  return _time(seconds ~/ records.length);
}

String _time(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

TextStyle _eyebrow(Color color) => GoogleFonts.nunito(
  color: color,
  fontSize: 10,
  fontWeight: FontWeight.w900,
  letterSpacing: .7,
);

BoxDecoration _cardDecoration(BuildContext context, {double radius = 23}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final colors = Theme.of(context).colorScheme;
  final edge = dark ? colors.outline : _edge;
  return BoxDecoration(
    color: dark ? colors.surfaceContainerHighest : const Color(0xFFFFFEFA),
    border: Border.all(color: edge, width: 2),
    borderRadius: BorderRadius.circular(radius),
    boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 4))],
  );
}

class _StatsGridPainter extends CustomPainter {
  const _StatsGridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x169B917B)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_StatsGridPainter oldDelegate) => false;
}

class _HeroGridPainter extends CustomPainter {
  const _HeroGridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x16FFFFFF)
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += 38) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y <= size.height; y += 38) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final center = Offset(size.width * .76, size.height * .54);
    final radius = size.height * .75;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x73FFB15C), Color(0x22FF8A4C), Color(0x00FF8A4C)],
          stops: [0, .45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_HeroGridPainter oldDelegate) => false;
}
