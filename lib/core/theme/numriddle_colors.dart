import 'package:material_ui/material_ui.dart';

/// NumRiddle design tokens. Read with:
/// `Theme.of(context).extension<NumRiddleColors>()!`
@immutable
class NumRiddleColors extends ThemeExtension<NumRiddleColors> {
  const NumRiddleColors({
    required this.exact,
    required this.onExact,
    required this.present,
    required this.onPresent,
    required this.absent,
    required this.onAbsent,
    required this.logic,
    required this.colorMatch,
    required this.multiplayer,
    required this.reward,
    required this.streak,
    required this.info,
    required this.raised,
    required this.outline,
    required this.textSecondary,
    required this.primaryStart,
    required this.primaryEnd,
  });

  // Feedback colors (reserved: never use these hues for other UI).
  final Color exact, onExact, present, onPresent, absent, onAbsent;
  // Mode + reward accents.
  final Color logic, colorMatch, multiplayer, reward, streak, info;
  // Surfaces and text.
  final Color raised, outline, textSecondary;
  // Primary action gradient.
  final Color primaryStart, primaryEnd;

  static const light = NumRiddleColors(
    exact: Color(0xFF2E8B62),
    onExact: Colors.white,
    present: Color(0xFFED713E),
    onPresent: Color(0xFF171A18),
    absent: Color(0xFFC9C6BC),
    onAbsent: Color(0xFF5E655F),
    logic: Color(0xFF4F6FE8),
    colorMatch: Color(0xFFD8478F),
    multiplayer: Color(0xFF7A52E0),
    reward: Color(0xFFF5B521),
    streak: Color(0xFFF0564A),
    info: Color(0xFF6D88C4),
    raised: Color(0xFFF3EEE2),
    outline: Color(0xFFE4DDCB),
    textSecondary: Color(0xFF5E655F),
    primaryStart: Color(0xFFED713E),
    primaryEnd: Color(0xFFFFB15C),
  );

  static const dark = NumRiddleColors(
    exact: Color(0xFF4CC38A),
    onExact: Color(0xFF171A18),
    present: Color(0xFFFF8A4C),
    onPresent: Color(0xFF171A18),
    absent: Color(0xFF4A514D),
    onAbsent: Color(0xFFA9B0AB),
    logic: Color(0xFF7C94FF),
    colorMatch: Color(0xFFFF7AB8),
    multiplayer: Color(0xFFA98BFF),
    reward: Color(0xFFFFCB47),
    streak: Color(0xFFFF7A6E),
    info: Color(0xFF8FA8DD),
    raised: Color(0xFF2C322D),
    outline: Color(0xFF363D38),
    textSecondary: Color(0xFFA9B0AB),
    primaryStart: Color(0xFFFF8A4C),
    primaryEnd: Color(0xFFFFC27A),
  );

  @override
  NumRiddleColors copyWith({Color? exact, Color? present, Color? absent}) =>
      NumRiddleColors(
        exact: exact ?? this.exact,
        onExact: onExact,
        present: present ?? this.present,
        onPresent: onPresent,
        absent: absent ?? this.absent,
        onAbsent: onAbsent,
        logic: logic,
        colorMatch: colorMatch,
        multiplayer: multiplayer,
        reward: reward,
        streak: streak,
        info: info,
        raised: raised,
        outline: outline,
        textSecondary: textSecondary,
        primaryStart: primaryStart,
        primaryEnd: primaryEnd,
      );

  @override
  NumRiddleColors lerp(ThemeExtension<NumRiddleColors>? other, double t) {
    if (other is! NumRiddleColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return NumRiddleColors(
      exact: l(exact, other.exact),
      onExact: l(onExact, other.onExact),
      present: l(present, other.present),
      onPresent: l(onPresent, other.onPresent),
      absent: l(absent, other.absent),
      onAbsent: l(onAbsent, other.onAbsent),
      logic: l(logic, other.logic),
      colorMatch: l(colorMatch, other.colorMatch),
      multiplayer: l(multiplayer, other.multiplayer),
      reward: l(reward, other.reward),
      streak: l(streak, other.streak),
      info: l(info, other.info),
      raised: l(raised, other.raised),
      outline: l(outline, other.outline),
      textSecondary: l(textSecondary, other.textSecondary),
      primaryStart: l(primaryStart, other.primaryStart),
      primaryEnd: l(primaryEnd, other.primaryEnd),
    );
  }
}
