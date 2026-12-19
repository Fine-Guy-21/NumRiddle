# SKILL.md — NumRiddle Flutter Engineering Standard

> **Status:** MANDATORY. Every agent (human or AI) MUST follow this file exactly.
> Deviation = implementation is rejected. If the skill does not cover a case,
> STOP and ask before inventing a pattern.

---

## 1. Scope

This project is a Flutter app called **NumRiddle** (a codebreaker puzzle game).
It uses:

- **Navigation:** `go_router`
- **State management:** `riverpod` (with `riverpod_generator`)
- **Networking:** `dio`
- **Secure storage:** `flutter_secure_storage`
- **Preferences:** `shared_preferences`
- **Audio:** `audioplayers`
- **Architecture:** Clean Architecture, layer-isolated, feature-first

All work — new screens, features, fixes, refactors — MUST conform to this doc.

**UI library note:** UI files import `package:material_ui/material_ui.dart`
(this project's alias for Flutter Material). NEVER `import 'package:flutter/material.dart'`
directly. `flutter/foundation.dart`, `flutter/services.dart`, and
`flutter/widgets.dart` are imported directly only when needed for non-UI utilities.

---

## 2. Non-Negotiables (hard rules)

1. Folder structure under `lib/` MUST match Section 3. No new top-level folders.
2. **Dependency direction is one-way only:**
   `presentation → application → domain ← data`
   - `domain/` MUST NOT import `flutter`, `material_ui`, `dio`, `riverpod`, `go_router`, or anything from `data/` or `features/`.
   - `data/` MUST NOT import `features/`.
   - `presentation/` MUST NOT import `data/` directly (only `application/`, `domain/`, `core/`).
3. All network calls MUST go through the shared `Dio` instance from
   `core/network/dio_client.dart` (via `dioProvider`). Never instantiate `Dio()`
   inside a feature.
4. All navigation MUST use `go_router` via `context.go/push/...` or the
   `routerProvider`. **NEVER** `Navigator.push` / `Navigator.of(context)` directly.
5. All state MUST use Riverpod providers. **NEVER** `setState` for app state
   (local ephemeral widget state like animation controllers is allowed).
6. All errors surfaced to UI MUST be `AppException` subtypes. Never leak
   `DioException` or raw stack traces into widgets.
7. Domain entities MUST be immutable (`final` fields, `const` constructors where
   possible, `copyWith`).
8. Models (DTOs) MUST live in `data/models/` and MUST expose `toEntity()`.
   Entities must NOT know about JSON.
9. Repository interfaces live in `domain/repositories/`. Implementations live
   in `data/repositories/`. Providers for implementations live next to the
   implementation.
10. Feature-scoped state lives in `features/<feature>/application/`.
    Screens/widgets live in `features/<feature>/presentation/`.
11. Shared UI must be extracted to `core/widgets/` (see Section 13). Duplicating
    buttons, dialogs, or layout in a feature is auto-reject.

---

## 3. Canonical Folder Structure

```
lib/
├── main.dart                               # bootstrap: dotenv, ProviderScope
├── app.dart                                # MaterialApp.router + theme
├── core/
│   ├── audio/
│   │   └── game_audio.dart
│   ├── constants/
│   │   └── app_env.dart
│   ├── error/
│   │   ├── app_exception.dart              # sealed hierarchy
│   │   └── error_handler.dart              # mapDioError
│   ├── network/
│   │   ├── api_endpoints.dart
│   │   ├── debug_http_log_interceptor.dart
│   │   └── dio_client.dart                 # dioProvider lives here
│   ├── router/
│   │   ├── app_router.dart                 # routerProvider
│   │   └── route_names.dart
│   ├── theme/
│   │   ├── app_theme.dart                  # buildAppTheme(brightness)
│   │   ├── numriddle_colors.dart           # NumRiddleColors extension
│   │   ├── numriddle_typography.dart       # GoogleFonts helpers
│   │   ├── numriddle_nav.dart              # NrBottomBar + NrNavIcon painter
│   │   └── numriddle_widgets.dart          # NrMascot, NrFeedbackTile, NrButton, …
│   └── widgets/
│       ├── async_value_widget.dart
│       ├── buttons/
│       │   ├── nr_pressable_button.dart
│       │   └── nr_primary_button.dart
│       ├── dialogs/
│       │   └── nr_confirmation_dialog.dart
│       ├── error_snackbar.dart
│       └── error_view.dart
│
├── domain/
│   ├── entities/
│   │   ├── feedback_mode.dart
│   │   ├── game_record.dart
│   │   ├── match_room.dart
│   │   ├── profile.dart
│   │   ├── session.dart
│   │   └── settings_preferences.dart
│   ├── services/
│   │   └── guess_engine.dart               # pure scoring logic
│   └── repositories/
│       ├── auth_repository.dart
│       ├── match_repository.dart
│       ├── profile_repository.dart
│       ├── settings_repository.dart
│       └── sync_repository.dart
│
├── data/
│   ├── datasources/
│   │   ├── auth_local_datasource.dart
│   │   ├── auth_remote_datasource.dart
│   │   ├── auth_social_datasource.dart
│   │   ├── match_remote_datasource.dart
│   │   ├── profile_remote_datasource.dart
│   │   ├── settings_local_datasource.dart
│   │   └── sync_remote_datasource.dart
│   ├── models/
│   │   ├── session_model.dart
│   │   ├── match_room_model.dart
│   │   ├── profile_model.dart
│   │   └── game_record_model.dart
│   └── repositories/
│       ├── auth_repository_impl.dart
│       ├── match_repository_impl.dart
│       ├── profile_repository_impl.dart
│       ├── settings_repository_impl.dart
│       └── sync_repository_impl.dart
│
└── features/
    ├── auth/
    │   ├── application/
    │   │   └── session_controller.dart
    │   └── presentation/
    │       └── screens/
    │           ├── splash_screen.dart
    │           └── login_screen.dart
    ├── home/
    │   └── presentation/
    │       └── screens/
    │           └── home_screen.dart
    ├── how_to_play/
    │   └── presentation/
    │       └── screens/
    │           └── how_to_play_screen.dart
    ├── multiplayer/
    │   └── presentation/
    │       └── screens/
    │           ├── multiplayer_screen.dart
    │           └── duel_screen.dart
    ├── profile/
    │   ├── application/
    │   │   ├── records_controller.dart
    │   │   └── sync_controller.dart
    │   └── presentation/
    │       └── screens/
    │           ├── profile_screen.dart
    │           └── statistics_dashboard.dart
    ├── settings/
    │   ├── application/
    │   │   └── settings_controller.dart
    │   └── presentation/
    │       └── screens/
    │           └── settings_screen.dart
    └── single_player/
        └── presentation/
            └── screens/
                ├── game_screen.dart
                └── result_screen.dart
```

**Rules**

- `features/` is **UI + orchestration only**. Business rules belong in `domain/`
  or shared services.
- If two features need the same entity/repository, it goes in `domain/` +
  `data/` (shared), not duplicated in a feature.
- If a repository is only used by one feature, it MAY live in
  `data/repositories/` still — but its interface MUST remain in
  `domain/repositories/`.
- **Forbidden:** `features/<x>/domain/` and `features/<x>/data/` subtrees. All
  domain + data code lives in the top-level `domain/` and `data/` trees,
  regardless of how many features consume it.

---

## 4. Layer Contracts

### 4.1 `domain/`

- Pure Dart. **Zero** Flutter / Dio / Riverpod / go_router imports.
- **Entities** — immutable, no JSON, no `fromJson`/`toJson`.
- **Services** — pure Dart (e.g., guess scoring). No side effects, no I/O.
- **Repositories** — abstract classes only. Methods return `Future<T>` or
  `Stream<T>`. Throw `AppException` subtypes.

```dart
// domain/entities/game_record.dart
class GameRecord {
  const GameRecord({
    required this.clientId,
    required this.mode,
    required this.attempts,
    required this.solved,
    required this.finishedAt,
  });
  final String clientId;
  final FeedbackMode mode;
  final int attempts;
  final bool solved;
  final DateTime finishedAt;

  GameRecord copyWith({int? attempts, bool? solved, DateTime? finishedAt}) =>
      GameRecord(
        clientId: clientId,
        mode: mode,
        attempts: attempts ?? this.attempts,
        solved: solved ?? this.solved,
        finishedAt: finishedAt ?? this.finishedAt,
      );
}

// domain/repositories/auth_repository.dart
abstract class AuthRepository {
  Future<Session> signInWithProvider({
    required String provider,
    required String token,
  });
  Future<Session> signInAsGuest();
  Future<void> linkIdentity({
    required String provider,
    required String token,
  });
  Future<Session?> currentSession();
  Future<void> signOut();
}
```

### 4.2 `data/`

- Owns JSON, Dio, secure storage, local DB, preferences.
- **Models** — DTOs with `fromJson`, `toJson`, `toEntity()`. Never referenced
  by UI.
- **Datasources** — one per remote/local source. Take `Dio` or a storage client
  via constructor injection.
- **Repositories** — implement the `domain` interface. Catch `DioException` and
  map via `error_handler.dart` → `AppException`. Expose their own `Provider`
  next to the implementation.

```dart
// data/models/session_model.dart
class SessionModel {
  const SessionModel({
    required this.accessToken,
    required this.refreshToken,
    required this.accessExpiresAt,
    required this.userId,
    this.deviceId,
  });

  factory SessionModel.fromJson(Map<String, dynamic> json) => SessionModel(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        accessExpiresAt: DateTime.parse(json['accessExpiresAt'] as String),
        userId: json['userId'] as String,
        deviceId: json['deviceId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'accessExpiresAt': accessExpiresAt.toIso8601String(),
        'userId': userId,
        'deviceId': deviceId,
      };

  Session toEntity() => Session(
        accessToken: accessToken,
        refreshToken: refreshToken,
        accessExpiresAt: accessExpiresAt,
        userId: userId,
        deviceId: deviceId,
      );

  final String accessToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
  final String userId;
  final String? deviceId;
}

// data/datasources/auth_remote_datasource.dart
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._dio);
  final Dio _dio;

  Future<SessionModel> signInWithProvider({
    required String provider,
    required String token,
    required String clientDeviceId,
    required String platform,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.providerSession,
      data: {
        'provider': provider,
        'token': token,
        'clientDeviceId': clientDeviceId,
        'platform': platform,
      },
    );
    return SessionModel.fromJson(res.data!);
  }
}

// data/repositories/auth_repository_impl.dart
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remote, this._local);
  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;

  @override
  Future<Session> signInWithProvider({
    required String provider,
    required String token,
  }) async {
    try {
      final deviceId = await _local.deviceId();
      final session = await _remote.signInWithProvider(
        provider: provider,
        token: token,
        clientDeviceId: deviceId,
        platform: _platform,
      );
      await _local.store(session);
      return session.toEntity();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
  // ...
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(
    AuthRemoteDataSource(ref.watch(dioProvider)),
    AuthLocalDataSource(),
  ),
);
```

### 4.3 `features/<feature>/application/`

- Riverpod controllers (prefer `AsyncNotifier` / `Notifier`).
- Orchestrates one or more repositories.
- No `BuildContext`, no widgets, no `import 'package:material_ui/material_ui.dart'`.

```dart
// features/auth/application/session_controller.dart
@riverpod
class SessionController extends _$SessionController {
  @override
  FutureOr<SessionState> build() async {
    final prefs = await SharedPreferences.getInstance();
    return SessionState(
      entryChoice: prefs.getString(_entryChoiceKey),
      legacyAccount: prefs.getBool(_googleLinkedKey) == true,
    );
  }

  Future<void> signInAsGuest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_entryChoiceKey, 'guest');
    await prefs.setBool(_googleLinkedKey, false);
    ref.invalidateSelf();
  }
}
```

### 4.4 `features/<feature>/presentation/`

- **Screens** are files directly under `presentation/` (`presentation/<name>_screen.dart`).
  No `screens/` subfolder.
- **Feature-local widgets** go under `presentation/widgets/` — only create this
  folder if the feature actually has widgets used by more than one of its
  screens. Single-screen widgets stay as private `_` classes in the screen file.
- Screens watch providers via `ref.watch`. Widgets receive data via constructor.
- Never call `ref.read(...).someMethod()` from `build()` — use callbacks /
  `onPressed`.
- All async UI MUST render via `AsyncValueWidget` (see Section 7).
- Screens **never** accept navigation callbacks. Use `context.go`/`context.push`
  directly (see Section 5).
- Screens expose `static const routeName` matching `RouteNames`.

---

## 5. Navigation — `go_router`

- Single `GoRouter` built in `core/router/app_router.dart`, exposed via
  `routerProvider`.
- Route paths/names ONLY as constants in `core/router/route_names.dart`.
- Shell route: `StatefulShellRoute.indexedStack` with four branches
  (`play`, `how-to-play`, `settings`, `profile`).
- Guards (auth redirect, onboarding) live in the router `redirect`. Do not
  duplicate guard logic in screens.
- Pass arguments via typed params or `state.extra` — never stringly-typed maps.

```dart
// core/router/route_names.dart
abstract final class RouteNames {
  static const splash = 'splash';
  static const splashPath = '/splash';
  static const login = 'login';
  static const loginPath = '/login';
  static const play = 'play';
  static const playPath = '/';
  static const howToPlay = 'how-to-play';
  static const howToPlayPath = '/how-to-play';
  static const settings = 'settings';
  static const settingsPath = '/settings';
  static const profile = 'profile';
  static const profilePath = '/profile';
  static const game = 'game';
  static const gamePath = '/game/:mode';
  static String gamePathFor(String mode) => '/game/$mode';
  static const result = 'result';
  static const resultPath = '/result';
  static const multiplayer = 'multiplayer';
  static const multiplayerPath = '/multiplayer';
  static const duel = 'duel';
  static const duelPath = '/duel/:matchId';
  static String duelPathFor(
    String matchId, {
    required int seat,
    String? roomCode,
  }) {
    final q = {'seat': '$seat', if (roomCode != null) 'roomCode': roomCode};
    return Uri(path: '/duel/$matchId', queryParameters: q).toString();
  }
}
```

Usage in UI:

```dart
context.go(RouteNames.settingsPath);
context.pushNamed(RouteNames.login);
```

---

## 6. Networking — `dio`

- One `Dio` instance via `dioProvider` in `core/network/dio_client.dart`.
- Interceptors: auth token injector, logging, error mapper — registered once.
- Endpoints as `static const` in `ApiEndpoints`. No inline string URLs in
  datasources.
- Timeouts, base URL, headers from env/config — never hardcoded in features.
- **Forbidden:** `http` package, raw `HttpClient`, or `Dio()` inside a feature.

---

## 7. Error Handling

- `AppException` subtypes (sealed): `NetworkException`, `ConfigurationException`,
  `AuthException`, `ForbiddenException`, `NotFoundException`, `ConflictException`,
  `ValidationException`, `ServerException`, `UnknownException`. All extend the
  sealed base `AppException` with `message` (via `code`) + optional `details`.
- `error_handler.dart` exposes:
  ```dart
  AppException mapDioError(DioException e);
  ```
- Repositories catch `DioException` → throw `AppException`. Controllers expose
  `AsyncValue` — no throwing from controllers into widgets.
- Widgets render errors through `ErrorView` inside `AsyncValueWidget`:

```dart
// core/widgets/async_value_widget.dart
class AsyncValueWidget<T> extends StatelessWidget {
  const AsyncValueWidget({
    required this.value,
    required this.data,
    this.loading,
    this.error,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T) data;
  final Widget? loading;
  final Widget Function(Object, StackTrace)? error;

  @override
  Widget build(BuildContext context) => value.when(
        data: data,
        loading: () =>
            loading ?? const Center(child: CircularProgressIndicator()),
        error: (e, st) => (error ?? (e, _) => ErrorView(message: '$e'))(e, st),
      );
}
```

---

## 8. Riverpod Conventions

- Use `flutter_riverpod` + `riverpod_annotation` (`@riverpod`) for new code;
  codegen output committed.
- Providers:
  - `Provider` — stateless DI (repositories, services, Dio).
  - `FutureProvider` / `StreamProvider` — read-only async data.
  - `AsyncNotifier` / `Notifier` — mutable state with actions.
  - `autoDispose` by default for feature-scoped controllers.
- Provider files live next to what they provide:
  - `dioProvider` → `core/network/dio_client.dart`
  - `routerProvider` → `core/router/app_router.dart`
  - `gameAudioProvider` → `core/audio/game_audio.dart`
  - repository impl provider → `data/repositories/*_impl.dart`
  - controller → `features/<feature>/application/*_controller.dart`
- `ref.watch` in `build`. `ref.read` inside callbacks only.
- Never `ProviderScope.containerOf` unless inside a non-widget class, and only
  when justified.

---

## 9. Naming

| Kind | Pattern | Example |
|---|---|---|
| Entity | `PascalCase` | `GameRecord` |
| Model (DTO) | `<Entity>Model` | `GameRecordModel` |
| Repository interface | `<Domain>Repository` | `AuthRepository` |
| Repository impl | `<Domain>RepositoryImpl` | `AuthRepositoryImpl` |
| Datasource | `<Domain><Remote\|Local\|Social>DataSource` | `AuthRemoteDataSource` |
| Controller | `<Feature>Controller` | `SessionController` |
| Provider | `<thing>Provider` | `authRepositoryProvider` |
| Screen | `<Feature>Screen` | `LoginScreen` |
| Route const | `RouteNames.<name>` / `<name>Path` | `RouteNames.loginPath` |
| Shared widget | `Nr<PascalCase>` | `NrPressableButton` |
| Feature-local widget | `_<PascalCase>` (private) | `_ModeCard` |
| File | `snake_case.dart` | `auth_repository_impl.dart` |

Shared widgets use the `Nr` prefix (NumRiddle). Feature-local widgets use `_`
(private) unless they are re-exported for tests.

---

## 10. Code Style

- `flutter analyze` MUST pass with zero warnings.
- `dart format` before hand-off.
- Prefer `const` constructors everywhere possible.
- Private members `_underscore`. Public APIs documented with `///` when
  non-obvious.
- No `print()` — use `debugPrint` or a logger (wired through `core`).
- No `dynamic` in public signatures.
- No `late` on fields that are set in `initState` unless truly necessary.
- No business logic in widgets.

---

## 11. Adding a New Feature — Checklist

Before writing code, an agent MUST confirm each item:

1. Feature name chosen (snake_case folder under `features/`).
2. Entities + repository interface added under `domain/`.
3. Model + datasource + repository impl + provider added under `data/`.
4. Controller(s) added under `features/<name>/application/`.
5. Screen(s) added under `features/<name>/presentation/`.
6. Route(s) registered in `app_router.dart` + `route_names.dart`.
7. Widgets extracted to `presentation/widgets/` **only** if reused across
   multiple screens in the feature; extracted to `core/widgets/` if reused
   across features. Single-screen helpers stay as private `_` classes in the
   screen file.
8. Errors flow through `AppException` → `AsyncValue` → `AsyncValueWidget`.
9. No direct `Dio()`, no `Navigator.*`, no `setState` for app state.
10. `flutter analyze` clean; imports respect dependency direction.

---

## 12. Forbidden Patterns (auto-reject)

- ❌ `Navigator.of(context).push(...)` / `Navigator.push(...)`
- ❌ `Dio()` instantiated outside `core/network/`
- ❌ `http` package usage
- ❌ `setState` for app state
- ❌ `jsonDecode` inside widgets or controllers
- ❌ `domain/` importing Flutter / Dio / Riverpod / go_router
- ❌ Entities with `fromJson`/`toJson`
- ❌ Repository implementations returning `DioException`
- ❌ Hardcoded URLs outside `api_endpoints.dart`
- ❌ Provider files placed arbitrarily (must follow Section 8)
- ❌ New top-level folders under `lib/`
- ❌ Copy-pasted entities across features
- ❌ `features/<x>/domain/` or `features/<x>/data/` (must live in top-level trees)
- ❌ `import 'package:flutter/material.dart'` (use `material_ui` alias)
- ❌ Screen constructors with navigation callbacks (`onStart`, `onProfile`, …)
- ❌ Re-implementing buttons, dialogs, or press animations in a feature

---

## 13. Shared Component Index

Agents MUST use these instead of inlining new ones. Adding a new shared widget
requires an entry here.

| Need | Use | Location |
|---|---|---|
| 3D pressable button (any color, icon, loading) | `NrPressableButton` | `core/widgets/buttons/nr_pressable_button.dart` |
| Primary gradient CTA | `NrPrimaryButton` | `core/widgets/buttons/nr_primary_button.dart` |
| Confirmation dialog | `NrConfirmationDialog` | `core/widgets/dialogs/nr_confirmation_dialog.dart` |
| AsyncValue rendering | `AsyncValueWidget<T>` | `core/widgets/async_value_widget.dart` |
| Error view | `ErrorView` | `core/widgets/error_view.dart` |
| Snackbars | `showMessageSnackBar`, `showErrorSnackBar` | `core/widgets/error_snackbar.dart` |
| Mascot | `NrMascot` (`NrPose.wave`, `think`, `run`) | `core/theme/numriddle_widgets.dart` |
| Feedback tile | `NrFeedbackTile` (`NrMark.exact`, `present`, `absent`, `empty`) | `core/theme/numriddle_widgets.dart` |
| Bottom nav bar | `NrBottomBar` + `nrDefaultDestinations` | `core/theme/numriddle_nav.dart` |
| Design tokens | `NumRiddleColors` (Theme extension) | `core/theme/numriddle_colors.dart` |
| App theme builder | `buildAppTheme(Brightness)` | `core/theme/app_theme.dart` |
| Audio service | `GameAudio`, `gameAudioProvider`, `GameSound` enum | `core/audio/game_audio.dart` |

Feature-local widgets live under `features/<feature>/presentation/widgets/`
and take plain data + callbacks only.

---

## 14. When in Doubt

If a requirement is not covered here:

1. STOP.
2. Ask for clarification or propose an addition to this SKILL.md.
3. Only after approval, implement.

**Do not improvise architecture.**

---

_End of SKILL.md_