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
    required this.done,
    required this.busyText,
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

  /// "Completed" in the Library, and its full progress bar (ST-18).
  final Color done;

  /// The import being read, in the Library (ST-18).
  final Color busyText;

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
    done: Color(0xFF2E7D4F),
    busyText: Color(0xFF8A5A00),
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
    done: Color(0xFF5CC08A),
    busyText: Color(0xFFF0B860),
  );

  /// The player (ST-14): dark in both app themes, from the `Player`
  /// mockup.
  static const player = ShravyaColors(
    background: PlayerColors.background,
    card: PlayerColors.panel,
    bar: PlayerColors.background,
    text: PlayerColors.text,
    textSecondary: PlayerColors.textSoft,
    border: PlayerColors.line,
    chip: PlayerColors.raised,
    accent: PlayerColors.accent,
    accentText: PlayerColors.link,
    selectedOutline: PlayerColors.wave,
    highlight: PlayerColors.amber,
    onAccent: PlayerColors.text,
    onAccentSecondary: Color(0xFFE4E2FA),
    previewBar: PlayerColors.line,
    onAccentChip: Color(0x29FFFFFF),
    onAccentOutline: Color(0x80FFFFFF),
    onAccentButtonText: PlayerColors.background,
    done: Color(0xFF5CC08A),
    busyText: Color(0xFFF0B860),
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
      done: l(done, other.done),
      busyText: l(busyText, other.busyText),
    );
  }
}

/// The player's own colours (ST-14 spec 4.11), from the `Player` mockup.
abstract final class PlayerColors {
  static const background = Color(0xFF1B1A2E);

  /// The Text view's panel.
  static const panel = Color(0xFF242240);

  /// The switch's track, the menu.
  static const raised = Color(0xFF2E2C4A);

  /// The progress bar's track, button outlines.
  static const line = Color(0xFF3A3858);
  static const text = Color(0xFFFFFFFF);
  static const textSoft = Color(0xFFC9C7DD);

  /// Text around the sentence being read (4.8:1 on the panel).
  static const textDim = Color(0xFF8F8DAA);

  /// "Section 3 of 5", the middle wave bars.
  static const amber = Color(0xFFE8A33D);
  static const wave = Color(0xFF8B89F0);
  static const accent = Color(0xFF3D3BB8);

  /// Links and text buttons.
  static const link = Color(0xFFC9C7FF);

  /// The "Jumped from page 57" banner (ST-16), and its text.
  static const banner = Color(0xFF2E2C4A);
  static const bannerText = Color(0xFFE4E2F2);
}

/// Sizes in the player (ST-14), from the `Player` mockup.
abstract final class PlayerSize {
  static const double heading = 30;
  static const double sentence = 17;
  static const double playButton = 76;
  static const double sideButton = 56;
  static const double controlIcon = 26;
  static const double playIcon = 30;
  static const double progressHeight = 6;
  static const double progressThumb = 16;
  static const double switchHeight = 38;
  static const double optionHeight = 48;
  static const double waveFrame = 220;
  static const double waveBarWidth = 5;
  static const double waveBarGap = 4;

  /// The mockup's 21 bar heights; the middle five are amber.
  static const List<double> waveBars = [
    24, 40, 62, 48, 86, 70, 104, 92, 126, 110, 136, //
    110, 126, 92, 104, 70, 86, 48, 62, 40, 24,
  ];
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
