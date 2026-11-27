import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/theme/sure_tokens.dart';

/// On-device finding: with Material 3's defaults, a disabled switch on a white
/// Sure card was nearly invisible (12% `onSurface` outline over a near-white
/// track, 38% knob) — the toggles on the Android auto-capture page read as
/// empty space until the notification permission was granted. The theme now
/// pins every switch state to Sure neutrals; these tests hold that contract.
void main() {
  /// WCAG relative luminance, for a plain contrast ratio between two opaque
  /// colors.
  double luminance(Color c) {
    double channel(double v) =>
        v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) * ((v + 0.055) / 1.055);
    return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  }

  double contrast(Color a, Color b) {
    final la = luminance(a);
    final lb = luminance(b);
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  for (final (name, theme, tokens) in [
    ('light', SureTheme.light, SureTokens.light),
    ('dark', SureTheme.dark, SureTokens.dark),
  ]) {
    test('$name switch states resolve to visible Sure neutrals', () {
      final switchTheme = theme.switchTheme;

      // Disabled knob is a readable grey, not a 38% ghost.
      expect(
        switchTheme.thumbColor?.resolve({WidgetState.disabled}),
        tokens.textSubdued,
      );
      // Disabled track keeps a filled pill.
      expect(
        switchTheme.trackColor?.resolve({WidgetState.disabled}),
        tokens.surfaceInset,
      );
      // The outline survives every not-on state, disabled included: it is what
      // makes the pill visible on the card in the first place.
      expect(
        switchTheme.trackOutlineColor?.resolve({WidgetState.disabled}),
        tokens.textSecondary,
      );
      expect(
        switchTheme.trackOutlineColor?.resolve({}),
        tokens.textSecondary,
      );

      // On state stays the Material primary track (null = default) and drops
      // the outline.
      expect(
        switchTheme.trackColor?.resolve({WidgetState.selected}),
        isNull,
      );
      expect(
        switchTheme.trackOutlineColor?.resolve({WidgetState.selected}),
        isNull,
      );
    });

    test('$name disabled knob stays distinguishable from the card', () {
      final switchTheme = theme.switchTheme;
      final knob = switchTheme.thumbColor!.resolve({WidgetState.disabled})!;
      final track = switchTheme.trackColor!.resolve({WidgetState.disabled})!;

      // The knob must be clearly darker than its own track...
      expect(
        contrast(knob, track),
        greaterThan(1.5),
        reason: 'disabled knob is lost against the disabled track',
      );
      // ...and the track edge must meet the 3:1 WCAG minimum for a control
      // boundary against the card it sits on (measured 4.7:1 light, 11.5:1
      // dark; M3's inherited 10% `outline` was 1.3:1 and vanished).
      final outline = switchTheme.trackOutlineColor!.resolve({
        WidgetState.disabled,
      })!;
      expect(
        contrast(outline, tokens.container),
        greaterThan(3.0),
        reason: 'disabled switch outline is not a readable control boundary',
      );
    });
  }
}
