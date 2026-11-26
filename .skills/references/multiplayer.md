# Multiplayer reference

## Contents
1. Principles
2. Entry gating ("go live")
3. Lobby: private rooms and matchmaking
4. Realtime transport abstraction
5. Match state machine and reducer
6. Reconnect and resume
7. Guess submission (no optimistic outcomes)
8. Lifecycle, background and offline
9. Anti-cheat and fairness
10. UI states checklist
11. Testing without a server

## 1. Principles

- **Server authoritative.** The client sends intent (a guess) and renders events. It never knows the secret and never decides a winner.
- **Events, not snapshots, as the live contract.** A monotonically increasing `seq` per match lets the client detect gaps, ignore duplicates and resume exactly.
- **Online-only.** Multiplayer features are disabled when offline with a clear message and a path back to single-player. Do not queue guesses for later.
- **Transport is replaceable.** The match logic depends on an interface; WebSocket and polling are two implementations.

## 2. Entry gating ("go live")

1. User taps Multiplayer on Home. Router redirect sends guests to Connect Account (see `routing.md`).
2. After authentication and migration, the user lands on `MultiplayerHomeScreen`.
3. Before any lobby action, check `networkStatus`. If offline: show an inline banner and disable Play/Create/Join.
4. Also verify the session is valid by the first API call, not by a pre-flight ping. 401 handling is in the interceptor.

The Connect screen copy should be about benefits: "Play live against others, save your progress, appear on leaderboards. Your existing games will be saved to your account."

## 3. Lobby

Two entry paths, both end in a `matchId`:

**Private room**: `POST /rooms` returns a short `code` (for example 6 chars, no ambiguous characters). Host shares it (share sheet, deep link `/multiplayer/join/:code`). Joiner calls `POST /rooms/join`. Both then open the match stream.

**Quick match**: `POST /matchmaking/queue` returns `ticketId`. Prefer realtime notification; fall back to polling `GET /matchmaking/queue/{ticketId}` every 1.5 to 2 s with a `CancelToken`. Show elapsed time and a Cancel button. On cancel or dispose: `DELETE` the ticket. Time out after about 60 s with "No opponents found. Try again or play a private room".

`LobbyController` (presentation) holds `LobbyUiState` (`idle | searching(elapsed) | matched(matchId) | error(failure)`) and delegates to `MatchmakingService` (application), which owns polling/timers and releases them on dispose.

## 4. Realtime transport abstraction

Domain interface:

```dart
abstract interface class MatchRealtimeSource {
  /// Emits ordered events after [afterSeq]. Completes or errors when the stream is lost.
  Stream<MatchEvent> connect({required String matchId, required int afterSeq});
  Future<void> close();
}
```

Implementations in `data/remote/`:

- `MatchWsClient` (default): obtains a single-use ticket (`POST /realtime/tickets` through Dio so auth/refresh apply), opens `WebSocketChannel.connect(Uri(... ticket, afterSeq))`, parses frames to DTOs to `MatchEvent`, answers server pings, sends client heartbeat every about 15 s, and closes cleanly on cancel.
- `MatchPollingClient` (fallback): loops `GET /matches/{id}/events?afterSeq=` with adaptive interval (500 ms to 1 s while live, slower in lobby), using Dio and a `CancelToken`. Use when the backend has no WebSocket yet or WebSockets are blocked. Same interface, so UI does not change.

Select the implementation in `multiplayer_providers.dart` based on config (`--dart-define=REALTIME=ws|poll`). Dio remains the single HTTP client for all REST and for ticket issuance; only the socket itself uses `web_socket_channel`. State this in the summary so the user knows why a second package exists.

## 5. Match state machine and reducer

```
waiting -> countdown -> live -> finished
   \________________________/--> cancelled
```

`MatchSessionService` (application) owns: connecting, applying `MatchReducer.reduce` to each event, exposing `Stream<MatchState>`, and handling reconnect. `MatchController` (presentation) is a thin `Notifier` mapping `MatchState` plus local input state to `MatchUiState`.

Reducer rules (pure, domain):
- Ignore events with `seq <= state.lastSeq` (duplicates after reconnect).
- If `seq > state.lastSeq + 1`, there is a gap: signal `needsResync`; the service fetches `GET /matches/{id}` snapshot (or events since `lastSeq`) and replays.
- `MatchFinished` is terminal; later events are ignored.

## 6. Reconnect and resume

Policy:
1. On stream error/close while `live` or `countdown`: set `connection = reconnecting`, keep showing the last state with a non-blocking banner.
2. Retry with backoff 0.5 s, 1 s, 2 s, 4 s, max 5 s, jittered, for up to the server's grace window (surface it from the match snapshot, e.g. 20 s). Resume with `afterSeq = state.lastSeq`.
3. On success, replayed events fold into state; banner disappears.
4. If the grace window is exceeded: show "Connection lost", fetch the snapshot once (the match may already be finished, with the server's result), and offer "Back to lobby".
5. App returns to foreground: check stream health; if dead, reconnect immediately; always reconcile with a snapshot if the app was backgrounded longer than a few seconds.
6. Distinguish transient network loss from auth loss: a 401 at ticket issuance goes through refresh; if refresh fails, end the session and return to Connect Account.

## 7. Guess submission (no optimistic outcomes)

```
User taps Guess(n)
  -> UI state: submitting (input disabled, spinner on the button, remember n)
  -> POST /matches/{id}/guess  with Idempotency-Key = clientGuessId (UUID)
       success -> response has {seq, hint, attempts}; the same data also arrives as an event;
                  reducer is idempotent via seq so either path may arrive first
       network error -> retry same request with same clientGuessId (safe: server dedupes)
       409 (not your turn / match over / duplicate guess) -> show message, resync snapshot
  -> UI state back to idle with new hint
```

Do not show "too high/low" or "you won" until the server confirms. It is fine to show the typed number as "sending...". Rate-limit local taps (ignore while submitting).

## 8. Lifecycle, background and offline

- `ref.onDispose` closes the realtime source and cancels timers. Leaving the screen by system back asks for confirmation (see routing), then calls `POST /matches/{id}/leave`.
- Backgrounding: the OS may suspend sockets. Do not try to keep them alive; rely on resume and grace window.
- Offline at match start: disable the CTA. Offline mid-match: reconnect policy above; guesses are not queued.
- Wakelock (`wakelock_plus`) during live matches is optional and should be a deliberate product choice.

## 9. Anti-cheat and fairness

- Secret never leaves the server before `MatchFinished`.
- Server enforces range, duplicate and rate limits and uses its own timestamps for ordering.
- Client-reported times and scores are ignored for ranked results.
- Ranked leaderboards consume only server-adjudicated matches. Imported single-player data is `source = client` and excluded.
- Obfuscate release builds (`--obfuscate --split-debug-info`) as a speed bump only; do not rely on it for security.
- Rotate WebSocket tickets, single-use and short-lived, so a leaked URL is useless.

## 10. UI states checklist

Lobby: idle, creating room, waiting for opponent (with code and share), searching, matched, error (with retry), offline.
Match: countdown, live (input idle / submitting / hint shown), opponent progress (attempts only), reconnecting, resyncing, finished (win/lose/draw with the revealed number), cancelled, connection lost.
Every state needs copy, an accessible label (Semantics) and a way out.

## 11. Testing without a server

- `FakeMatchRealtimeSource` implements the interface with a `StreamController` you push events into. It lets tests drive: normal game, duplicate events, a gap, disconnect then resume, and finish.
- Reducer tests: table-driven over event sequences.
- Service tests: assert reconnect schedule using `fake_async` and that `afterSeq` is sent correctly.
- Controller tests: `submitting` blocks double taps; error paths return to idle.
- One integration test against a local mock server (a tiny Dart `shelf` WebSocket server in `test/support/`) is worth having for the ticket + resume flow, if the budget allows.