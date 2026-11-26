# Dio networking reference

## Contents
1. Layout
2. Client factory and interceptor order
3. Auth interceptor with single-flight refresh
4. Retry policy
5. Error mapping
6. Cancellation and lifecycle
7. Caching and conditional requests
8. DTOs and mappers
9. API contract (assumed backend)
10. Testing

## 1. Layout

```
core/network/
├── api_endpoints.dart            # path constants only
├── dio_client.dart               # buildDio(...) factory
├── connectivity_provider.dart
├── interceptors/
│   ├── headers_interceptor.dart  # app version, locale, request id
│   ├── auth_interceptor.dart     # attach token, refresh on 401
│   ├── retry_interceptor.dart
│   └── logging_interceptor.dart  # debug only, redact Authorization and bodies with secrets
└── error_mapper.dart             # DioException -> Failure
```

Feature remote data sources (`features/*/data/remote/*_api.dart`) take the `Dio` through their constructor and know endpoints and DTOs. Repositories take the API classes.

## 2. Client factory and interceptor order

```dart
Dio buildDio({required String baseUrl, required TokenStore tokens, required Future<bool> Function() refresh, required void Function() onSessionExpired}) {
  final dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 8),
    sendTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
    headers: {'Accept': 'application/json'},
    validateStatus: (s) => s != null && s >= 200 && s < 300,
  ));
  dio.interceptors.addAll([
    HeadersInterceptor(),
    AuthInterceptor(dio: dio, tokens: tokens, refresh: refresh, onSessionExpired: onSessionExpired),
    RetryInterceptor(dio: dio),
    if (kDebugMode) LoggingInterceptor(),
  ]);
  return dio;
}
```

Order rationale: headers first so every request, including retries and refresh calls, carries them; auth before retry so a retried request gets the fresh token; logging last so it sees the final request and response.

The refresh call itself must **not** pass through the auth interceptor's 401 handling (infinite loop risk). Use a second plain `Dio` instance for `/auth/refresh` or mark the request with `extra: {'skipAuth': true}`.

Base URL and environment come from `--dart-define` (`API_BASE_URL`, `WS_BASE_URL`, `ENV`), read in `core/constants/env.dart`. No secrets in the app bundle.

## 3. Auth interceptor with single-flight refresh

Requirements:
- Attach `Authorization: Bearer <access>` unless `extra['skipAuth'] == true`.
- Use `QueuedInterceptor` (or a manual `Completer`) so that when ten requests fail with 401 at once, only **one** refresh call happens and the other nine wait, then retry with the new token.
- Retry the original request once after a successful refresh; mark the retry (`extra['retried'] = true`) to prevent loops.
- If refresh fails (401/403 from refresh endpoint), clear tokens, call `onSessionExpired` (auth controller goes to Guest, router redirects away from multiplayer), and reject with `UnauthorizedFailure`.
- Rotate refresh tokens if the backend does; persist new ones before retrying.

See `assets/templates/auth_interceptor.dart` for a complete implementation.

## 4. Retry policy

Retry only when it is safe:
- Methods: GET/HEAD always; POST/PUT/DELETE **only** if the request carries an `Idempotency-Key` header (sync pushes, guess submissions with `clientGuessId`).
- Conditions: connection errors, timeouts, 502/503/504, and 429 honoring `Retry-After`.
- Never retry 4xx other than 408/429.
- Backoff: 300 ms * 2^n with jitter, max 3 attempts. Respect cancellation.
- The sync outbox has its own, longer backoff schedule (minutes) layered above this; do not duplicate responsibilities. Interceptor retry handles blips; outbox backoff handles outages.

## 5. Error mapping

```dart
Failure mapDioError(DioException e) => switch (e.type) {
  DioExceptionType.connectionTimeout ||
  DioExceptionType.sendTimeout ||
  DioExceptionType.receiveTimeout ||
  DioExceptionType.connectionError => const NetworkFailure(),
  DioExceptionType.cancel => const CancelledFailure(),
  DioExceptionType.badResponse => switch (e.response?.statusCode) {
    401 => const UnauthorizedFailure(),
    403 => const ForbiddenFailure(),
    404 => const NotFoundFailure(),
    409 => ConflictFailure(code: _code(e)),
    422 => ValidationFailure(fields: _fields(e)),
    final c? when c >= 500 => ServerFailure(statusCode: c),
    _ => UnknownFailure(e),
  },
  _ => UnknownFailure(e),
};
```

Backend error body convention (assumed): `{"error": {"code": "room_full", "message": "...", "fields": {...}}}`. Parse `code` so the UI can show specific copy for `room_full`, `match_not_found`, `already_in_match`, etc. Mapping happens in the **repository** (data layer) via a helper `guard(() => api.call())` that returns `Result<T>`.

## 6. Cancellation and lifecycle

- Create a `CancelToken` inside providers that issue requests on behalf of a screen and cancel it in `ref.onDispose`. Leaving the lobby cancels matchmaking polling; a cancelled request must not update state.
- The matchmaking queue is server-side state: also call `DELETE /v1/matchmaking/queue` explicitly when the user cancels or the controller disposes (fire and forget with a short timeout).
- Cancelled requests map to `CancelledFailure`, which controllers ignore rather than show.

## 7. Caching and conditional requests

- `GET /v1/leaderboard` and `GET /v1/me`: store `ETag` with the cached payload; send `If-None-Match`; treat 304 as "cache is fresh". Allow 304 in `validateStatus` for these calls only, or handle it in the interceptor.
- Stale-while-revalidate for leaderboard: show cached rows immediately (from Drift `remote_cache`), refresh in the background, update on arrival. TTL around 60 s for foreground refresh.
- Do not use a generic HTTP cache package for authenticated user data; cache explicitly in the repository where invalidation rules are known.

## 8. DTOs and mappers

- DTOs: `freezed` + `json_serializable`, in `data/remote/dto/`. Use `@JsonKey(name: ...)` and `explicitToJson: true`.
- Mappers: extension methods `toDomain()` / `toDto()` in `data/mappers/`. Entities never import DTOs.
- Parse defensively: unknown enum values map to an `unknown` case rather than crashing (`@JsonKey(unknownEnumValue: ...)`). The backend will gain new states before every client updates.
- For large payloads (sync pull with hundreds of items) decode in `Isolate.run`; Dio's `transformer` can be replaced with `BackgroundTransformer` (the default already offloads big JSON).

## 9. API contract (assumed backend)

Implement this or adapt it. Put it in the project as `docs/api_contract.md` so the backend team can build against it. All paths are under `/v1`. JSON everywhere. Times are ISO-8601 UTC.

**Auth**
- `POST /auth/register` `{email, password, displayName}` -> `{accessToken, refreshToken, expiresIn, account}`
- `POST /auth/login` `{email, password}` -> same
- `POST /auth/oauth` `{provider: google|apple, idToken}` -> same
- `POST /auth/refresh` `{refreshToken}` -> `{accessToken, refreshToken, expiresIn}`
- `POST /auth/logout` `{refreshToken}` -> 204

**Account**
- `GET /me` -> `{id, displayName, avatarId, createdAt, stats}` (ETag)
- `PATCH /me` `{displayName?, avatarId?}`
- `DELETE /me` -> 204

**Sync**
- `POST /sync/push` (header `Idempotency-Key`) `{deviceId, items:[{clientId, type, payload, clientCreatedAt}]}` -> `{results:[{clientId, status: accepted|duplicate|rejected, reason?}], serverStats}`
- `GET /sync/pull?cursor=&limit=` -> `{items:[{id, type, payload, serverVersion}], nextCursor, hasMore}`

**Multiplayer (REST)**
- `POST /rooms` `{config}` -> `{roomId, code, expiresAt}` (private room)
- `POST /rooms/join` `{code}` -> `{matchId}`
- `POST /matchmaking/queue` `{mode}` -> `{ticketId}`; `GET /matchmaking/queue/{ticketId}` -> `{status: searching|matched, matchId?}`; `DELETE /matchmaking/queue/{ticketId}`
- `GET /matches/{id}` -> snapshot `{status, players, config, lastSeq, myAttempts, myHints[], startsAt?}` (never contains the secret before finish)
- `POST /matches/{id}/guess` (header `Idempotency-Key: <clientGuessId>`) `{guess}` -> `{seq, hint, attempts}`
- `POST /matches/{id}/leave`
- `GET /matches/{id}/events?afterSeq=` -> events for polling fallback and resume
- `GET /matches?cursor=` -> match history page
- `POST /realtime/tickets` -> `{ticket, expiresIn}` single-use WebSocket ticket (avoids putting the JWT in the URL)

**Realtime**
- `wss://.../v1/matches/{id}/stream?ticket=...&afterSeq=N`; server sends events, client sends `{type:"ping"}`.

**Leaderboard**
- `GET /leaderboard?scope=global|friends&period=week|all&cursor=` (ETag)

Server rules to state explicitly in the contract: server owns the secret; rate-limits guesses per player per second; validates range and duplicates; adjudicates winners with server timestamps; rejects sync items with implausible data (attempts > maxAttempts, secret outside range) and flags them `rejected`.

## 10. Testing

- Unit-test interceptors with a fake `HttpClientAdapter` (or `http_mock_adapter`): 401 then refresh success, concurrent 401s (assert exactly one refresh call), refresh failure signs out, retry only idempotent requests, no retry loops.
- Unit-test `mapDioError` with a table.
- Repository tests use fake API classes returning DTOs; assert `Result` mapping and cache writes.
- Never hit the real network in unit or widget tests.