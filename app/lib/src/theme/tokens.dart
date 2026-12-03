// Design tokens (spec 4.3): every colour, font, size and corner in the app.
// Values come from design/README.md and the mockups. Screens read these
// through the theme; they never type a colour or size of their own.
import 'package:material_ui/material_ui.dart';

/// Colours that change between Light and Dark.
@immutable
class ShravyaColors extends ThemeExtension<ShravyaColors> {
  const ShravyaColors({
    required this.background,
    required this.card,
    required this.bar,
    required this.text,
    required this.textSecondary,
    required this.border,
    required this.chip,
    required this.accent,
    required this.accentText,
    required this.selectedOutline,
    required this.highlight,
    required this.onAccent,
    required this.onAccentSecondary,
    required this.previewBar,
    required this.onAccentChip,
    required this.onAccentOutline,
    required this.onAccentButtonText,
  });

  final Color background;
  final Color card;
  final Color bar;
  final Color text;
  final Color textSecondary;
  final Color border;

  /// Soft accent fill (avatars, chips).
  final Color chip;

  /// Fill colour of accent surfaces, such as the Home card.
  final Color accent;

  /// The accent used for text and icons on the background, card or bar.
  final Color accentText;

  /// Outline of a selected option.
  final Color selectedOutline;

  /// Saffron.
  final Color highlight;

  /// Text on an accent surface.
  final Color onAccent;

  /// Secondary text on an accent surface.
  final Color onAccentSecondary;

  /// The grey bars in the small theme pictures in Settings.
  final Color previewBar;

  /// Chip fill on the accent card (white, 16%).
  final Color onAccentChip;

  /// Outline of the outlined button on the accent card (white, 50%).
  final Color onAccentOutline;

  /// Text on the white button of the accent card.
  final Color onAccentButtonText;

  static const light = ShravyaColors(
    background: Color(0xFFF7F5F0),
    card: Color(0xFFFFFFFF),
    bar: Color(0xFFFFFFFF),
    text: Color(0xFF1B1A2E),
    textSecondary: Color(0xFF5C5B6E),
    border: Color(0xFFE7E4DC),
    chip: Color(0xFFE6E3F7),
    accent: Color(0xFF3D3BB8),
    accentText: Color(0xFF3D3BB8),
    selectedOutline: Color(0xFF3D3BB8),
    highlight: Color(0xFFE8A33D),
    onAccent: Color(0xFFFFFFFF),
    onAccentSecondary: Color(0xFFE4E2FA),
    previewBar: Color(0xFFD9D6CC),
    onAccentChip: Color(0x29FFFFFF),
    onAccentOutline: Color(0x80FFFFFF),
    onAccentButtonText: Color(0xFF1B1A2E),
  );

  static const dark = ShravyaColors(
    background: Color(0xFF121120),
    card: Color(0xFF1F1D33),
    bar: Color(0xFF1A1930),
    text: Color(0xFFF2F1FA),
    textSecondary: Color(0xFFA9A7C2),
    border: Color(0xFF2E2C4A),
    chip: Color(0xFF2E2C4A),
    accent: Color(0xFF3D3BB8),
    accentText: Color(0xFFA9A8FF),
    selectedOutline: Color(0xFF8B89F0),
    highlight: Color(0xFFE8A33D),
    onAccent: Color(0xFFFFFFFF),
    onAccentSecondary: Color(0xFFE4E2FA),
    previewBar: Color(0xFF3A3858),
    onAccentChip: Color(0x29FFFFFF),
    onAccentOutline: Color(0x80FFFFFF),
    onAccentButtonText: Color(0xFF1B1A2E),
  );

  @override
  ShravyaColors copyWith() => this;

  @override
  ShravyaColors lerp(ShravyaColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ShravyaColors(
      background: l(background, other.background),
      card: l(card, other.card),
      bar: l(bar, other.bar),
      text: l(text, other.text),
      textSecondary: l(textSecondary, other.textSecondary),
      border: l(border, other.border),
      chip: l(chip, other.chip),
      accent: l(accent, other.accent),
      accentText: l(accentText, other.accentText),
      selectedOutline: l(selectedOutline, other.selectedOutline),
      highlight: l(highlight, other.highlight),
      onAccent: l(onAccent, other.onAccent),
      onAccentSecondary: l(onAccentSecondary, other.onAccentSecondary),
      previewBar: l(previewBar, other.previewBar),
      onAccentChip: l(onAccentChip, other.onAccentChip),
      onAccentOutline: l(onAccentOutline, other.onAccentOutline),
      onAccentButtonText: l(onAccentButtonText, other.onAccentButtonText),
    );
  }
}

/// Corner sizes.
abstract final class ShravyaRadii {
  static const double small = 12;
  static const double medium = 18;
  static const double large = 24;
  static const double hero = 28;
  static const double round = 999;
}

/// Spacing.
abstract final class ShravyaSpace {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 20;
  static const double xxl = 24;

  /// Side padding of every screen.
  static const double screen = 24;
}

/// Font families, as declared in pubspec.yaml.
abstract final class ShravyaFonts {
  static const String heading = 'Manrope';
  static const String body = 'Inter';
  static const String devanagari = 'NotoSansDevanagari';
}

/// Text sizes and weights.
abstract final class ShravyaText {
  static const double screenTitle = 28;
  static const int screenTitleWeight = 800;
  static const double heroTitle = 22;
  static const double cardTitle = 16;
  static const double body = 15;
  static const double label = 14;
  static const double small = 13;
  static const double sectionLabel = 13;
  static const double sectionLabelSpacing = 0.8;
  static const double tabLabel = 11;
  static const double chip = 12;
  static const double barTitle = 18;
  static const double devanagariBeside = 16;
}

/// Sizes of things other than text.
abstract final class ShravyaSize {
  static const double tabIcon = 22;
  static const double minTouch = 48;
  static const double themePreviewWidth = 56;
  static const double themePreviewHeight = 84;

  /// The bottom bar's labels stop growing at this text scale, so 4 tabs fit.
  static const double tabLabelMaxScale = 1.5;

  /// The Home card (mockup): chips, buttons, button icons, wave bars.
  static const double chipHeight = 26;
  static const double heroButtonHeight = 50;
  static const double heroButtonIcon = 20;
  static const double outlineWidth = 1.5;
  static const double waveBarWidth = 4;
  static const double waveBarGap = 3;
  static const List<double> waveBars = [14, 28, 42, 22, 50, 34, 18, 38, 12];

  /// The type badge on the import screen's file card.
  static const double fileBadge = 40;
}

extension ShravyaThemeContext on BuildContext {
  ShravyaColors get colors => Theme.of(this).extension<ShravyaColors>()!;
}
