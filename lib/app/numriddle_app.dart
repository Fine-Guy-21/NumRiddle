import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:numriddle/core/audio/game_audio.dart';
import 'package:numriddle/app/launch_splash_screen.dart';
import 'package:numriddle/app/theme/numriddle_nav.dart';
import 'package:numriddle/app/theme/numriddle_theme.dart';
import 'package:numriddle/features/home/presentation/home_screen.dart';
import 'package:numriddle/features/how_to_play/presentation/screens/how_to_play_screen.dart';
import 'package:numriddle/features/auth/data/social_auth_service.dart';
import 'package:numriddle/features/auth/presentation/login_screen.dart';
import 'package:numriddle/features/profile/presentation/profile_page.dart';
import 'package:numriddle/features/multiplayer/data/multiplayer_api.dart';
import 'package:numriddle/features/multiplayer/data/multiplayer_providers.dart';
import 'package:numriddle/features/multiplayer/presentation/multiplayer_screen.dart';
import 'package:numriddle/features/settings/presentation/settings_screen.dart';
import 'package:numriddle/features/single_player/presentation/game_screen.dart';
import 'package:numriddle/core/widgets/failure_snackbar.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';
import 'package:numriddle/shared/domain/game_record.dart';
import 'package:numriddle/app/theme/numriddle_widgets.dart';

enum _AccountDataChoice { keepLocal, merge, useAccount }

const _dlgBlue = Color(0xFF4F6FE8);
const _dlgGreen = Color(0xFF2E9F78);
const _dlgEdge = Color(0xFFE5DDC9);

class NumRiddleApp extends StatefulWidget {
  const NumRiddleApp({super.key});

  @override
  State<NumRiddleApp> createState() => _NumRiddleAppState();
}

class _NumRiddleAppState extends State<NumRiddleApp> {
  static const _themeModeKey = 'numriddle.settings.theme_mode.v1';
  static const _soundKey = 'numriddle.settings.sound.v1';
  static const _hapticsKey = 'numriddle.settings.haptics.v1';

  ThemeMode _themeMode = ThemeMode.light;
  bool _sound = true;
  bool _haptics = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSettings());
  }

  Future<void> _loadSettings() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _themeMode = preferences.getString(_themeModeKey) == 'dark'
          ? ThemeMode.dark
          : ThemeMode.light;
      _sound = preferences.getBool(_soundKey) ?? true;
      _haptics = preferences.getBool(_hapticsKey) ?? true;
    });
  }

  void _setTheme(ThemeMode value) {
    setState(() => _themeMode = value);
    unawaited(
      SharedPreferences.getInstance().then(
        (preferences) => preferences.setString(_themeModeKey, value.name),
      ),
    );
  }

  void _setSound(bool value) {
    setState(() => _sound = value);
    unawaited(
      SharedPreferences.getInstance().then(
        (preferences) => preferences.setBool(_soundKey, value),
      ),
    );
  }

  void _setHaptics(bool value) {
    setState(() => _haptics = value);
    unawaited(
      SharedPreferences.getInstance().then(
        (preferences) => preferences.setBool(_hapticsKey, value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NumRiddle',
    debugShowCheckedModeBanner: false,
    themeMode: _themeMode,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    home: AppShell(
      themeMode: _themeMode,
      sound: _sound,
      haptics: _haptics,
      onTheme: _setTheme,
      onSound: _setSound,
      onHaptics: _setHaptics,
    ),
  );
}

ThemeData _theme(Brightness brightness) => buildNumRiddleTheme(brightness);

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    required this.themeMode,
    required this.sound,
    required this.haptics,
    required this.onTheme,
    required this.onSound,
    required this.onHaptics,
    super.key,
  });

  final ThemeMode themeMode;
  final bool sound;
  final bool haptics;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<bool> onSound;
  final ValueChanged<bool> onHaptics;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  static const _recordsKey = 'numriddle.game_records.v1';
  static const _entryChoiceKey = 'numriddle.auth.entry_choice.v1';
  static const _googleLinkedKey = 'numriddle.auth.google_linked.v1';
  static const _googlePictureUrlKey = 'numriddle.profile.google_picture_url.v1';
  static const _syncCursorKeyPrefix = 'numriddle.sync.cursor.v1.';
  static const _googleRecoveryAttemptKey =
      'numriddle.auth.google_recovery_attempt.v1';

  int _tab = 0;
  bool _showSplash = true;
  bool _showEntryChoice = false;
  bool _accountMode = false;
  bool _accountVerified = false;
  Set<String> _connectedProviders = {};
  final List<GameRecord> _records = [];
  final GameAudio _audio = GameAudio();
  final SocialAuthService _socialAuth = SocialAuthService();
  String? _avatarUrl;
  bool _googleRecoveryInProgress = false;
  bool _syncInProgress = false;
  bool _syncRequestedAgain = false;
  int _syncGeneration = 0;
  late final Future<void> _recordsLoaded;
  late final StreamSubscription<List<ConnectivityResult>>
  _connectivitySubscription;

  MultiplayerApi get _multiplayerApi => ref.read(multiplayerApiProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recordsLoaded = _loadRecords();
    _multiplayerApi.onGuestSessionCreated = _tryDailyGoogleRecovery;
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      if (_isOnline(results) && _accountMode) {
        if (_accountVerified) {
          unawaited(_syncGameRecords());
        } else {
          unawaited(_refreshAccountProfile());
        }
      }
    });
    unawaited(_audio.setEnabled(widget.sound));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_audio.setAppActive(state == AppLifecycleState.resumed));
    if (state == AppLifecycleState.resumed &&
        !_showSplash &&
        !_showEntryChoice &&
        _accountMode) {
      unawaited(_refreshAccountProfile());
      if (_accountVerified) unawaited(_syncGameRecords());
    }
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sound != widget.sound) {
      unawaited(_audio.setEnabled(widget.sound));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_connectivitySubscription.cancel());
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _menuFeedback() {
    if (widget.sound) unawaited(_audio.play(GameSound.button));
    if (widget.haptics) unawaited(HapticFeedback.selectionClick());
  }

  Future<void> _loadRecords() async {
    final preferences = await SharedPreferences.getInstance();
    final savedRecords = preferences.getString(_recordsKey);
    if (savedRecords == null) {
      return;
    }
    try {
      final decoded = jsonDecode(savedRecords);
      if (decoded is! List) {
        return;
      }
      final records = decoded
          .whereType<Map<String, dynamic>>()
          .map(GameRecord.fromJson)
          .toList();
      if (mounted) {
        setState(() => _records.addAll(records));
      }
      await preferences.setString(
        _recordsKey,
        jsonEncode(records.map((record) => record.toJson()).toList()),
      );
    } on FormatException {
      return;
    }
  }

  Future<void> _recordFinished(GameRecord record) async {
    await _recordsLoaded;
    if (!mounted) {
      return;
    }
    setState(() => _records.insert(0, record));
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _recordsKey,
      jsonEncode(_records.map((record) => record.toJson()).toList()),
    );
    if (_accountMode) unawaited(_syncGameRecords());
  }

  Future<void> _logout() async {
    _syncGeneration++;
    _syncRequestedAgain = false;
    _accountMode = false;
    _accountVerified = false;
    await _recordsLoaded;
    final api = _multiplayerApi;
    var historySaved = true;
    if (_records.isNotEmpty) {
      try {
        await api.pushGameRecords(
          _records.map((record) => record.toJson()).toList(growable: false),
        );
      } on Object {
        historySaved = false;
      }
    }
    var serverLogoutSucceeded = true;
    try {
      await api.logout();
    } on Object {
      serverLogoutSucceeded = false;
    }

    final preferences = await SharedPreferences.getInstance();
    final userDataKeys = preferences
        .getKeys()
        .where(
          (key) =>
              key == _recordsKey ||
              key.startsWith('numriddle.auth.') ||
              key.startsWith('numriddle.profile.') ||
              key.startsWith(_syncCursorKeyPrefix),
        )
        .toList();
    for (final key in userDataKeys) {
      await preferences.remove(key);
    }
    if (!mounted) return;
    setState(() {
      _records.clear();
      _showEntryChoice = true;
      _accountMode = false;
      _accountVerified = false;
      _connectedProviders = {};
      _avatarUrl = null;
      _tab = 0;
    });
    final message = !serverLogoutSucceeded
        ? 'Local data cleared. Server sign-out could not be confirmed.'
        : !historySaved
        ? 'Logged out and local data cleared. Some rounds could not be synced.'
        : 'Logged out. Local account data was cleared.';
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _dismissSplash() async {
    if (!mounted) {
      return;
    }
    final preferences = await SharedPreferences.getInstance();
    final entryChoice = preferences.getString(_entryChoiceKey);
    final legacyAccount =
        entryChoice == null && preferences.getBool(_googleLinkedKey) == true;
    if (!mounted) return;
    setState(() {
      _showSplash = false;
      _showEntryChoice = entryChoice == null && !legacyAccount;
      _accountMode =
          entryChoice == 'google' || entryChoice == 'account' || legacyAccount;
      _accountVerified = false;
    });
    if (_accountMode) unawaited(_refreshAccountProfile());
  }

  Future<void> _refreshAccountProfile({bool allowGoogleRecovery = true}) async {
    try {
      final profile = await _multiplayerApi.getProfile(
        allowGuestCreation: false,
      );
      final identities = profile['identities'];
      final providers = <String>{};
      if (identities is List) {
        for (final identity in identities.whereType<Map>()) {
          final provider = identity['provider'];
          if (provider is String) providers.add(provider);
        }
      }
      final hasGoogleIdentity = providers.contains('GOOGLE');
      final hasAccountIdentity = providers.isNotEmpty;
      final preferences = await SharedPreferences.getInstance();
      if (hasAccountIdentity) {
        await _multiplayerApi.markCurrentSessionAsAccount();
      }
      if (hasGoogleIdentity) {
        await preferences.setBool(_googleLinkedKey, true);
      }
      if (mounted) {
        setState(() {
          _connectedProviders = providers;
          _avatarUrl =
              profile['avatarUrl'] as String? ??
              preferences.getString(_googlePictureUrlKey);
          _accountVerified = hasAccountIdentity;
        });
      }
      if (hasAccountIdentity) {
        unawaited(_syncGameRecords());
      } else if (allowGoogleRecovery &&
          preferences.getBool(_googleLinkedKey) == true) {
        await _tryDailyGoogleRecovery(force: true);
      }
    } on Object {
      if (allowGoogleRecovery) {
        try {
          final preferences = await SharedPreferences.getInstance();
          if (preferences.getBool(_googleLinkedKey) == true) {
            await _tryDailyGoogleRecovery(force: true);
          }
        } on Object {
          return;
        }
      }
      return;
    }
  }

  Future<void> _continueWithGoogle() => _connectProvider('GOOGLE');

  void _connectGoogleFromSettings() =>
      unawaited(_connectProviderFromSettings('GOOGLE'));

  void _connectFacebookFromSettings() =>
      unawaited(_connectProviderFromSettings('FACEBOOK'));

  Future<void> _connectProviderFromSettings(String provider) async {
    try {
      await _connectProvider(provider);
    } on Object catch (error) {
      if (mounted) showFailureSnackBar(context, error);
    }
  }

  Future<void> _connectProvider(String provider) async {
    final token = provider == 'GOOGLE'
        ? await _socialAuth.googleIdToken()
        : await _socialAuth.facebookAccessToken();
    if (token == null) return;

    final api = _multiplayerApi;
    if (_accountMode) {
      if (!_accountVerified) {
        await _refreshAccountProfile();
      }
      if (!_accountVerified) {
        throw StateError('Account session is unavailable.');
      }
      await api.linkIdentity(provider: provider, token: token);
      await _refreshAccountProfile();
      return;
    }

    await _recordsLoaded;
    final localSession = await api.captureSession();
    final localRecords = List<GameRecord>.of(_records);
    var selectedAccount = false;
    try {
      final session = await api.signInWithIdentity(
        provider: provider,
        token: token,
      );
      final profile = await api.getProfile(allowGuestCreation: false);
      final (remoteRecords, remoteCursor) = await _pullAllGameRecords(api);
      final choice = localRecords.isEmpty
          ? _AccountDataChoice.merge
          : await _chooseAccountData(
              provider: provider,
              localCount: localRecords.length,
              accountCount: remoteRecords.length,
            );

      if (choice == null || choice == _AccountDataChoice.keepLocal) return;

      final records = switch (choice) {
        _AccountDataChoice.keepLocal => localRecords,
        _AccountDataChoice.merge => _mergeRecords(localRecords, remoteRecords),
        _AccountDataChoice.useAccount => remoteRecords,
      }..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));

      if (choice == _AccountDataChoice.merge) {
        await api.pushGameRecords(
          localRecords.map((record) => record.toJson()).toList(),
        );
      }

      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_entryChoiceKey, 'account');
      await preferences.setBool(
        _googleLinkedKey,
        provider == 'GOOGLE' || _connectedProviders.contains('GOOGLE'),
      );
      final pictureUrl = session['pictureUrl'];
      if (provider == 'GOOGLE' &&
          pictureUrl is String &&
          pictureUrl.isNotEmpty) {
        await preferences.setString(_googlePictureUrlKey, pictureUrl);
      }
      final deviceId = await api.syncDeviceId;
      await preferences.setString(
        '$_syncCursorKeyPrefix$deviceId',
        choice == _AccountDataChoice.merge ? '0' : remoteCursor,
      );
      await preferences.setString(
        _recordsKey,
        jsonEncode(records.map((record) => record.toJson()).toList()),
      );
      if (mounted) {
        setState(() {
          _records
            ..clear()
            ..addAll(records);
          _showEntryChoice = false;
          _accountMode = true;
          _accountVerified = true;
          _connectedProviders = _providerSet(profile['identities']);
          _avatarUrl = profile['avatarUrl'] as String?;
        });
      }
      selectedAccount = true;
      unawaited(_syncGameRecords());
    } finally {
      if (!selectedAccount) await api.restoreSession(localSession);
    }
  }

  Future<_AccountDataChoice?> _chooseAccountData({
    required String provider,
    required int localCount,
    required int accountCount,
  }) {
    final providerName = provider == 'GOOGLE' ? 'Google' : 'Facebook';
    return showDialog<_AccountDataChoice>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x99171A18),
      builder: (context) => _AccountDataDialog(
        providerName: providerName,
        localCount: localCount,
        accountCount: accountCount,
      ),
    );
  }

  Future<(List<GameRecord>, String)> _pullAllGameRecords(
    MultiplayerApi api,
  ) async {
    final records = <GameRecord>[];
    var cursor = '0';
    var hasMore = true;
    while (hasMore) {
      final page = await api.pullGameRecords(cursor);
      final pageRecords = page['records'];
      if (pageRecords is List) {
        records.addAll(
          pageRecords.whereType<Map>().map(
            (record) => GameRecord.fromJson(Map<String, dynamic>.from(record)),
          ),
        );
      }
      cursor = page['nextCursor'] as String;
      hasMore = page['hasMore'] == true;
    }
    return (records, cursor);
  }

  List<GameRecord> _mergeRecords(
    List<GameRecord> local,
    List<GameRecord> remote,
  ) => mergeGameRecords(local, remote);

  Set<String> _providerSet(Object? identities) {
    if (identities is! List) return {};
    return identities
        .whereType<Map>()
        .map((identity) => identity['provider'])
        .whereType<String>()
        .toSet();
  }

  Future<void> _continueAsGuest() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_entryChoiceKey, 'guest');
    await preferences.setBool(_googleLinkedKey, false);
    if (!mounted) return;
    setState(() {
      _showEntryChoice = false;
      _accountMode = false;
      _accountVerified = false;
    });
  }

  void _facebookComingSoon() {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Facebook sign-in is coming soon.')),
      );
  }

  bool _isOnline(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  Future<void> _syncGameRecords() async {
    if (!_accountMode || !_accountVerified || !mounted) return;
    if (_syncInProgress) {
      _syncRequestedAgain = true;
      return;
    }
    final syncGeneration = _syncGeneration;
    _syncInProgress = true;
    try {
      await _recordsLoaded;
      if (syncGeneration != _syncGeneration) return;
      final api = _multiplayerApi;
      final deviceId = await api.syncDeviceId;
      if (syncGeneration != _syncGeneration) return;
      final records = _records.toList(growable: false);
      for (var start = 0; start < records.length; start += 100) {
        final batch = records
            .skip(start)
            .take(100)
            .map((record) => record.toJson())
            .toList(growable: false);
        await api.pushGameRecords(batch);
        if (syncGeneration != _syncGeneration) return;
      }

      final preferences = await SharedPreferences.getInstance();
      if (syncGeneration != _syncGeneration) return;
      final cursorKey = '$_syncCursorKeyPrefix$deviceId';
      var cursor = preferences.getString(cursorKey) ?? '0';
      final merged = {for (final record in _records) record.clientId: record};
      var hasMore = true;
      while (hasMore) {
        final page = await api.pullGameRecords(cursor);
        if (syncGeneration != _syncGeneration) return;
        final remoteRecords = page['records'];
        if (remoteRecords is List) {
          for (final remote in remoteRecords.whereType<Map>()) {
            final record = GameRecord.fromJson(
              Map<String, dynamic>.from(remote),
            );
            merged.putIfAbsent(record.clientId, () => record);
          }
        }
        cursor = page['nextCursor'] as String;
        hasMore = page['hasMore'] == true;
        final ordered = merged.values.toList()
          ..sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
        if (mounted) {
          setState(() {
            _records
              ..clear()
              ..addAll(ordered);
          });
        }
        await preferences.setString(
          _recordsKey,
          jsonEncode(ordered.map((record) => record.toJson()).toList()),
        );
        await preferences.setString(cursorKey, cursor);
      }
    } on Object catch (error) {
      debugPrint('[SYNC] Background sync failed (${error.runtimeType}).');
    } finally {
      _syncInProgress = false;
      if (_syncRequestedAgain && mounted) {
        _syncRequestedAgain = false;
        unawaited(_syncGameRecords());
      }
    }
  }

  Future<void> _tryDailyGoogleRecovery({bool force = false}) async {
    if (_googleRecoveryInProgress) return;
    _googleRecoveryInProgress = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(_googleLinkedKey) != true) return;
      final now = DateTime.now().toUtc();
      final lastAttempt = DateTime.tryParse(
        preferences.getString(_googleRecoveryAttemptKey) ?? '',
      );
      if (!force &&
          lastAttempt != null &&
          now.difference(lastAttempt).inHours < 24) {
        return;
      }
      await preferences.setString(
        _googleRecoveryAttemptKey,
        now.toIso8601String(),
      );

      final token = await _socialAuth.tryGoogleIdTokenSilently();
      if (token == null || !mounted) return;
      await _multiplayerApi.signInWithIdentity(
        provider: 'GOOGLE',
        token: token,
      );
      await _refreshAccountProfile(allowGoogleRecovery: false);
    } on Object {
      return;
    } finally {
      _googleRecoveryInProgress = false;
    }
  }

  void _start(FeedbackMode mode) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          mode: mode,
          sound: widget.sound,
          haptics: widget.haptics,
          audio: _audio,
          onFinished: (record) => unawaited(_recordFinished(record)),
        ),
      ),
    );
  }

  void _openMultiplayer() {
    if (!_accountMode) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Connect with Google to play online.')),
        );
      return;
    }
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MultiplayerScreen(repository: ref.read(matchRepositoryProvider)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return LaunchSplashScreen(onComplete: _dismissSplash);
    }
    if (_showEntryChoice) {
      return LoginScreen(
        onGoogle: _continueWithGoogle,
        onFacebook: _facebookComingSoon,
        onGuest: _continueAsGuest,
      );
    }

    final pages = [
      HomeScreen(
        onStart: _start,
        onMultiplayer: _openMultiplayer,
        onProfile: () => setState(() => _tab = 3),
        avatarUrl: _avatarUrl,
        onButtonTapDown: _menuFeedback,
        onRules: () {
          setState(() => _tab = 1);
        },
      ),
      const HowToPlayScreen(),
      SettingsScreen(
        themeMode: widget.themeMode,
        sound: widget.sound,
        haptics: widget.haptics,
        onTheme: widget.onTheme,
        onSound: widget.onSound,
        onHaptics: widget.onHaptics,
        googleConnected: _connectedProviders.contains('GOOGLE'),
        facebookConnected: _connectedProviders.contains('FACEBOOK'),
        onConnectGoogle: _connectGoogleFromSettings,
        onConnectFacebook: _connectFacebookFromSettings,
        onTapDown: _menuFeedback,
      ),
      ProfileScreen(
        records: _records,
        api: _accountMode ? _multiplayerApi : null,
        fallbackAvatarUrl: _avatarUrl,
        onLogout: _accountMode ? _logout : null,
      ),
    ];
    return Scaffold(
      // backgroundColor: Colors.transparent,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsGeometry.only(bottom: 80),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: IndexedStack(index: _tab, children: pages),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: NrBottomBar(
            selectedIndex: _tab,
            onTapDown: _menuFeedback,
            onSelected: (index) {
              setState(() => _tab = index);
            },
          ),
        ),
      ),
    );
  }
}

class _AccountDataDialog extends StatelessWidget {
  const _AccountDataDialog({
    required this.providerName,
    required this.localCount,
    required this.accountCount,
  });

  final String providerName;
  final int localCount;
  final int accountCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final edge = dark ? colors.outline : _dlgEdge;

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
                      'Choose game history',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fredoka(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick what happens to your rounds when you link $providerName.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.nunito(
                        fontSize: 13.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _CountChip(
                            icon: Icons.phone_android_rounded,
                            label: 'THIS DEVICE',
                            count: localCount,
                            color: _dlgBlue,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CountChip(
                            icon: Icons.cloud_done_rounded,
                            label: providerName.toUpperCase(),
                            count: accountCount,
                            color: _dlgGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _ChoiceCard(
                      primary: true,
                      tag: 'RECOMMENDED',
                      icon: Icons.merge_rounded,
                      accent: const Color(0xFFED713E),
                      title: 'Link local rounds',
                      description:
                          'Upload local rounds and combine both histories.',
                      onTap: () =>
                          Navigator.pop(context, _AccountDataChoice.merge),
                    ),
                    const SizedBox(height: 10),
                    _ChoiceCard(
                      icon: Icons.cloud_download_rounded,
                      accent: _dlgBlue,
                      title: 'Use connected account',
                      description: 'Replace this device’s history with the account’s rounds.',
                      onTap: () =>
                          Navigator.pop(context, _AccountDataChoice.useAccount),
                    ),
                    const SizedBox(height: 10),
                    _ChoiceCard(
                      icon: Icons.link_off_rounded,
                      accent: colors.onSurfaceVariant,
                      title: 'Keep local, unlinked',
                      description: 'Keep this device’s history separate from the account.',
                      onTap: () =>
                          Navigator.pop(context, _AccountDataChoice.keepLocal),
                    ),
                  ],
                ),
              ),
            ),
            // Mascot peeking over the top edge.
            Positioned(
              top: -70,
              left: 0,
              right: 0,
              child: Center(
                child: NrMascot(
                  pose: NrPose.think,
                  size: 128,
                  semanticLabel: 'NumRiddle mascot thinking',
                ),
              ),
            ),
            // Close button, top right.
            Positioned(
              top: 6,
              right: 6,
              child: Semantics(
                button: true,
                label: 'Close',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(context),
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

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withAlpha(90), width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.nunito(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .4,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  '$count ${count == 1 ? 'round' : 'rounds'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.fredoka(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tactile 3D option card, same press behaviour as the game buttons.
class _ChoiceCard extends StatefulWidget {
  const _ChoiceCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
    required this.onTap,
    this.primary = false,
    this.tag,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String description;
  final VoidCallback onTap;
  final bool primary;
  final String? tag;

  @override
  State<_ChoiceCard> createState() => _ChoiceCardState();
}

class _ChoiceCardState extends State<_ChoiceCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final primary = widget.primary;
    final border = dark ? colors.outline : _dlgEdge;
    final fg = primary ? const Color(0xFF171A18) : colors.onSurface;
    final sub = primary ? const Color(0xCC171A18) : colors.onSurfaceVariant;
    final edge = primary ? const Color(0xFFA9471F) : border;
    final dy = _down ? 3.0 : 0.0;

    return Semantics(
      button: true,
      label: '${widget.title}. ${widget.description}',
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
            transform: Matrix4.translationValues(0, dy, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: primary
                  ? const LinearGradient(
                      colors: [Color(0xFFED713E), Color(0xFFFFB15C)],
                    )
                  : null,
              color: primary ? null : colors.surface,
              borderRadius: BorderRadius.circular(22),
              border: primary ? null : Border.all(color: border, width: 2),
              boxShadow: [BoxShadow(color: edge, offset: Offset(0, 4 - dy))],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: primary ? const Color(0x40FFFFFF) : widget.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 25,
                    color: primary ? const Color(0xFF171A18) : Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            widget.title,
                            style: GoogleFonts.fredoka(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                          if (widget.tag != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF171A18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                widget.tag!,
                                style: GoogleFonts.nunito(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: .4,
                                  color: const Color(0xFFFFC27A),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.description,
                        style: GoogleFonts.nunito(
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: sub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: fg, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
