# go_router reference

## Contents
1. Route table
2. Router provider and refresh bridge
3. Redirect logic (guest gating)
4. The "Connect account" flow and returnTo
5. Shell navigation
6. In-game back handling
7. Deep links
8. Testing routes

## 1. Route table

Declare every path once in `app/router/routes.dart`:

```dart
abstract final class Routes {
  static const home = '/';
  static const singleHome = '/single';
  static const singleGame = '/single/play';
  static String singleResult(String id) => '/single/result/$id';
  static const multiHome = '/multiplayer';
  static const lobby = '/multiplayer/lobby';
  static String match(String id) => '/multiplayer/match/$id';
  static String joinRoom(String code) => '/multiplayer/join/$code';
  static const profile = '/profile';
  static const leaderboard = '/leaderboard';
  static const settings = '/settings';
  static const connectAccount = '/connect-account';
  static const login = '/connect-account/login';
  static const register = '/connect-account/register';
  static const migrating = '/connect-account/syncing';

  static bool requiresAccount(String location) => location.startsWith('/multiplayer');
}
```

| Path | Access | Screen |
|---|---|---|
| `/` | everyone | Home (mode picker) |
| `/single/**` | everyone | Offline game |
| `/profile`, `/settings` | everyone | Local stats/history; account section shows "Connect" for guests |
| `/leaderboard` | everyone to view; shows "Connect to compete" CTA for guests | cached remote data |
| `/multiplayer/**` | **account required** | Lobby, match |
| `/connect-account/**` | everyone | Login, register, migration progress |

## 2. Router provider and refresh bridge

Create the router **once**. Re-evaluate redirects by notifying a `Listenable` when auth changes, instead of rebuilding the router.

```dart
@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final refresh = RouterRefresh(ref);       // ChangeNotifier that notifies on auth/migration changes
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(ref, state),
    routes: buildRoutes(),
    errorBuilder: (_, state) => NotFoundScreen(location: state.uri.toString()),
  );
}

class RouterRefresh extends ChangeNotifier {
  RouterRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, __) => notifyListeners());
    ref.listen(migrationStateProvider, (_, __) => notifyListeners());
  }
}
```

Use `ref.read` for state inside `redirectFor` (the redirect runs on demand; the refresh bridge is what triggers re-evaluation).

## 3. Redirect logic

Keep it a pure function of `(authState, migrationState, location)` so it is unit-testable.

```dart
String? redirectFor(Ref ref, GoRouterState state) {
  final auth = ref.read(authControllerProvider);
  final migration = ref.read(migrationStateProvider);
  final loc = state.matchedLocation;

  final isAuthed = auth is Authenticated;
  final inConnectFlow = loc.startsWith(Routes.connectAccount);

  // 1. Migration in progress: pin the user to the progress screen so they cannot start a
  //    multiplayer match against half-synced data or leave mid-migration.
  if (migration.isRunning && loc != Routes.migrating) return Routes.migrating;

  // 2. Guests cannot enter multiplayer.
  if (!isAuthed && Routes.requiresAccount(loc)) {
    return Uri(path: Routes.connectAccount, queryParameters: {'returnTo': state.uri.toString()}).toString();
  }

  // 3. Authenticated users have no reason to see login/register.
  if (isAuthed && (loc == Routes.login || loc == Routes.register || loc == Routes.connectAccount)) {
    return state.uri.queryParameters['returnTo'] ?? Routes.multiHome;
  }
  return null;
}
```

Rules:
- Redirects must be fast and synchronous. No awaiting network inside `redirect`. Initial auth state comes from bootstrap (tokens present or not), not from a request.
- Guard against loops: every branch returns a location that the same function maps to `null`.
- Validate `returnTo`: only accept relative paths starting with `/` and not starting with `//` to prevent open redirects from deep links.
- A token that later turns out expired is handled by the Dio refresh interceptor. If refresh fails, `authController` moves to `Guest`/signed-out and the refresh bridge triggers redirect away from multiplayer automatically.

## 4. Connect-account flow and returnTo

```
/multiplayer (guest)
   -> redirect /connect-account?returnTo=/multiplayer
   -> Connect screen explains benefits: play live, keep your stats, leaderboard
   -> Login / Register / social sign-in
   -> authController becomes Authenticated and AccountLinkCoordinator starts
   -> redirect pins to /connect-account/syncing (progress UI with retry)
   -> migration completes
   -> router navigates to returnTo (default /multiplayer)
```

Tell the user plainly what will happen to their local data: "Your games so far will be saved to your account." Offer Skip only when it makes sense (user can still connect without migrating is **not** recommended; migration should be automatic).

The Connect screen can also be reached voluntarily from Profile/Settings with no `returnTo`.

## 5. Shell navigation

Use `StatefulShellRoute.indexedStack` for bottom navigation (Home, Profile, Leaderboard, Settings). Each branch keeps its own navigator stack. The active game screen sits **outside** the shell (full screen, no bottom bar) as a top-level route to prevent accidental tab switches mid-game.

## 6. In-game back handling

- Wrap `GameScreen` and `MatchScreen` in `PopScope(canPop: false, onPopInvokedWithResult: ...)` to show a "Leave game?" dialog.
- Single-player: leaving keeps the game `inProgress` (resumable) unless the user chooses Quit, which marks `abandoned`.
- Multiplayer: leaving triggers an explicit `leaveMatch` call and counts as forfeit after the grace period. Make the dialog say so.

## 7. Deep links

- `joinRoom` path (`/multiplayer/join/:code`) supports sharing room codes. A guest opening the link is redirected to connect with `returnTo` preserving the code, so after login they land directly in the room.
- Android App Links and iOS Universal Links need server-side association files; list them in your summary as a backend/ops TODO rather than silently skipping.
- Use `state.pathParameters` and `state.uri.queryParameters`. Pass entity ids, not whole objects, through routes; screens load by id from providers (state restoration friendly).

## 8. Testing routes

- Unit-test `redirectFor` with a table: guest to `/multiplayer` yields connect redirect with `returnTo`; authed to login yields `returnTo`; migration running pins to syncing; guest to `/single` yields `null`.
- Widget-test one full guest to connect to returnTo navigation with fake auth.