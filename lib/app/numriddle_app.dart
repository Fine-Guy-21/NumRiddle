import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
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

enum _AccountDataChoice { keepLocal, merge, useAccount }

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
    await _recordsLoaded;
    final api = _multiplayerApi;
    if (_records.isNotEmpty) {
      await api.pushGameRecords(
        _records.map((record) => record.toJson()).toList(growable: false),
      );
    }
    await api.logout();

    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_entryChoiceKey, 'guest');
    await preferences.setBool(_googleLinkedKey, false);
    await preferences.remove(_googlePictureUrlKey);
    if (!mounted) return;
    setState(() {
      _accountMode = false;
      _accountVerified = false;
      _connectedProviders = {};
      _avatarUrl = null;
      _tab = 0;
    });
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'History saved. You are signed out; local rounds remain on this device.',
          ),
        ),
      );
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

  Future<void> _continueWithGoogle() =>
      _connectProvider('GOOGLE', fromEntryFlow: true);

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

  Future<void> _connectProvider(
    String provider, {
    bool fromEntryFlow = false,
  }) async {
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
      final choice = localRecords.isEmpty && remoteRecords.isEmpty
          ? _AccountDataChoice.merge
          : await _chooseAccountData(
              provider: provider,
              localCount: localRecords.length,
              accountCount: remoteRecords.length,
            );

      if (choice == null || choice == _AccountDataChoice.keepLocal) {
        if (fromEntryFlow) {
          await _continueAsGuest();
        }
        return;
      }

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
      builder: (context) => AlertDialog(
        title: const Text('Choose game history'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This device has $localCount local rounds. The $providerName account has $accountCount rounds.',
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: () =>
                  Navigator.pop(context, _AccountDataChoice.keepLocal),
              child: const Text('Keep local, unlinked'),
            ),
            const Text(
              'Keep this device’s history separate from the account.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(context, _AccountDataChoice.merge),
              child: const Text('Link local rounds'),
            ),
            const Text(
              'Upload local rounds and combine both histories.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, _AccountDataChoice.useAccount),
              child: const Text('Use connected account'),
            ),
            const Text(
              'Replace this device’s history with the account’s rounds.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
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
    _syncInProgress = true;
    try {
      await _recordsLoaded;
      final api = _multiplayerApi;
      final deviceId = await api.syncDeviceId;
      final records = _records.toList(growable: false);
      for (var start = 0; start < records.length; start += 100) {
        final batch = records
            .skip(start)
            .take(100)
            .map((record) => record.toJson())
            .toList(growable: false);
        await api.pushGameRecords(batch);
      }

      final preferences = await SharedPreferences.getInstance();
      final cursorKey = '$_syncCursorKeyPrefix$deviceId';
      var cursor = preferences.getString(cursorKey) ?? '0';
      final merged = {for (final record in _records) record.clientId: record};
      var hasMore = true;
      while (hasMore) {
        final page = await api.pullGameRecords(cursor);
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
