// Tokens, contrast and the built themes (tasks B2, B3, B4, B5).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya/src/theme/app_theme.dart';
import 'package:shravya/src/theme/tokens.dart';

/// WCAG relative luminance and contrast ratio.
double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('tokens match spec 4.3', () {
    const expected = {
      'background': (0xFFF7F5F0, 0xFF121120),
      'card': (0xFFFFFFFF, 0xFF1F1D33),
      'bar': (0xFFFFFFFF, 0xFF1A1930),
      'text': (0xFF1B1A2E, 0xFFF2F1FA),
      'textSecondary': (0xFF5C5B6E, 0xFFA9A7C2),
      'border': (0xFFE7E4DC, 0xFF2E2C4A),
      'chip': (0xFFE6E3F7, 0xFF2E2C4A),
      'accent': (0xFF3D3BB8, 0xFF3D3BB8),
      'accentText': (0xFF3D3BB8, 0xFFA9A8FF),
      'selectedOutline': (0xFF3D3BB8, 0xFF8B89F0),
      'highlight': (0xFFE8A33D, 0xFFE8A33D),
    };
    Map<String, Color> asMap(ShravyaColors c) => {
      'background': c.background,
      'card': c.card,
      'bar': c.bar,
      'text': c.text,
      'textSecondary': c.textSecondary,
      'border': c.border,
      'chip': c.chip,
      'accent': c.accent,
      'accentText': c.accentText,
      'selectedOutline': c.selectedOutline,
      'highlight': c.highlight,
    };
    for (final MapEntry(key: name, value: (light, dark)) in expected.entries) {
      test(name, () {
        expect(asMap(ShravyaColors.light)[name], Color(light));
        expect(asMap(ShravyaColors.dark)[name], Color(dark));
      });
    }
    test('radii', () {
      expect(ShravyaRadii.small, 12);
      expect(ShravyaRadii.medium, 18);
      expect(ShravyaRadii.large, 24);
    });
  });

  group('contrast meets WCAG AA (plan 4.6)', () {
    for (final (name, c) in [
      ('light', ShravyaColors.light),
      ('dark', ShravyaColors.dark),
    ]) {
      // Text pairs need 4.5; icon-only pairs and large text need 3.
      final pairs = <(String, Color, Color, double)>[
        ('text on background', c.text, c.background, 4.5),
        ('text on card', c.text, c.card, 4.5),
        ('secondary on background', c.textSecondary, c.background, 4.5),
        ('secondary on card', c.textSecondary, c.card, 4.5),
        ('secondary on bar', c.textSecondary, c.bar, 4.5),
        ('accent text on background', c.accentText, c.background, 4.5),
        ('accent text on card', c.accentText, c.card, 4.5),
        ('accent text on bar', c.accentText, c.bar, 4.5),
        ('on accent on accent', c.onAccent, c.accent, 4.5),
        ('secondary on accent', c.onAccentSecondary, c.accent, 4.5),
        ('selected outline on card', c.selectedOutline, c.card, 3),
        // The Library (ST-18).
        ('done on card', c.done, c.card, 4.5),
        ('busy text on card', c.busyText, c.card, 4.5),
        ('secondary on border (type badge)', c.textSecondary, c.border, 4.5),
        ('accent text on chip (Open)', c.accentText, c.chip, 4.5),
        ('background on text (chosen chip)', c.background, c.text, 4.5),
        ('selected outline on border (bar)', c.selectedOutline, c.border, 3),
      ];
      for (final (label, fg, bg, min) in pairs) {
        test('$name: $label', () {
          final ratio = contrast(fg, bg);
          expect(
            ratio,
            greaterThanOrEqualTo(min),
            reason: '$label is ${ratio.toStringAsFixed(2)}:1',
          );
        });
      }
    }
  });

  group('built themes', () {
    for (final b in Brightness.values) {
      test('$b', () {
        final theme = buildTheme(b);
        final c = theme.extension<ShravyaColors>()!;
        expect(theme.brightness, b);
        expect(
          c,
          b == Brightness.dark ? ShravyaColors.dark : ShravyaColors.light,
        );
        expect(theme.scaffoldBackgroundColor, c.background);
        expect(theme.colorScheme.surface, c.card);
        expect(theme.colorScheme.onSurface, c.text);
        expect(theme.textTheme.headlineLarge!.fontFamily, ShravyaFonts.heading);
        expect(theme.textTheme.headlineLarge!.fontSize, 28);
        expect(theme.textTheme.headlineLarge!.fontWeight, FontWeight.w800);
        expect(theme.textTheme.headlineLarge!.fontVariations, [
          const FontVariation('wght', 800),
        ]);
        expect(theme.textTheme.bodyLarge!.fontFamily, ShravyaFonts.body);
        expect(theme.textTheme.bodyLarge!.fontFamilyFallback, [
          ShravyaFonts.devanagari,
        ]);
      });
    }
  });

  testWidgets('real fonts are loaded in tests (B5)', (tester) async {
    const size = 20.0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Text(
            'Shravya',
            style: shravyaStyle(
              family: ShravyaFonts.heading,
              size: size,
              weight: 800,
            ),
          ),
        ),
      ),
    );
    // The square test font makes every letter exactly `size` wide.
    final width = tester.getSize(find.text('Shravya')).width;
    expect(width, lessThan(7 * size * 0.9));
  });
}
