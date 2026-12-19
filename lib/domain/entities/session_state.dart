import 'package:numriddle/domain/entities/profile.dart';

/// Where the user landed on first launch.
///
/// The old app had a separate `google` value; it is migrated to [account] on
/// read (see `SessionController._initialize`).
enum EntryChoice {
  guest,
  account;

  static EntryChoice? tryFromString(String? value) => switch (value) {
    'guest' => EntryChoice.guest,
    'account' || 'google' => EntryChoice.account,
    _ => null,
  };
}

class SessionState {
  const SessionState({
    this.isInitialized = false,
    this.splashComplete = false,
    this.entryChoice,
    this.isAccountVerified = false,
    this.connectedProviders = const {},
    this.avatarUrl,
  });

  /// Preferences have been read.
  final bool isInitialized;

  /// Splash animation has finished.
  final bool splashComplete;

  /// `null` = first launch → login screen required.
  final EntryChoice? entryChoice;

  /// True when the current account session was confirmed by a profile fetch.
  final bool isAccountVerified;

  final Set<IdentityProvider> connectedProviders;
  final String? avatarUrl;

  bool get isAccountMode => entryChoice == EntryChoice.account;
  bool get isGuestMode => entryChoice == EntryChoice.guest;
  bool get needsOnboarding => entryChoice == null;
  bool get hasGoogle => connectedProviders.contains(IdentityProvider.google);
  bool get hasFacebook =>
      connectedProviders.contains(IdentityProvider.facebook);

  SessionState copyWith({
    bool? isInitialized,
    bool? splashComplete,
    Object? entryChoice = _sentinel,
    bool? isAccountVerified,
    Set<IdentityProvider>? connectedProviders,
    Object? avatarUrl = _sentinel,
  }) => SessionState(
    isInitialized: isInitialized ?? this.isInitialized,
    splashComplete: splashComplete ?? this.splashComplete,
    entryChoice: identical(entryChoice, _sentinel)
        ? this.entryChoice
        : entryChoice as EntryChoice?,
    isAccountVerified: isAccountVerified ?? this.isAccountVerified,
    connectedProviders: connectedProviders ?? this.connectedProviders,
    avatarUrl: identical(avatarUrl, _sentinel)
        ? this.avatarUrl
        : avatarUrl as String?,
  );
}

const Object _sentinel = Object();
