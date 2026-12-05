// The player's Wave view: 21 bars that move while reading, and the sentence
// being read (ST-14 spec 4.4, plan 3.8).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reading/reading_controller.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'text_panel.dart';

/// One bar's rise and fall: 1.1 s up, 1.1 s down (the mockup's CSS).
const waveHalf = Duration(milliseconds: 1100);

class WavePanel extends ConsumerStatefulWidget {
  const WavePanel({super.key});

  @override
  ConsumerState<WavePanel> createState() => _WavePanelState();
}

class _WavePanelState extends ConsumerState<WavePanel>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(vsync: this, duration: waveHalf * 2);

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  /// Moves only while reading, and never with reduced motion.
  void _sync(bool move) {
    if (move && !_wave.isAnimating) {
      _wave.repeat();
    } else if (!move && _wave.isAnimating) {
      _wave.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(
      readingProvider.select((s) => s.status == ReadingStatus.playing),
    );
    final still = MediaQuery.disableAnimationsOf(context);
    _sync(playing && !still);
    final at = playerPlace(ref);
    final blocks = at == null
        ? null
        : ref.watch(nearbyBlocksProvider(at.block)).value;
    String? sentence;
    for (final b in blocks ?? const []) {
      if (b.id == at!.block) {
        final (a, e) = sentenceRange(b, at.offset);
        sentence = b.text.substring(a, e).trim();
      }
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: ExcludeSemantics(
            child: AspectRatio(
              aspectRatio: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: PlayerSize.waveFrame,
                  maxHeight: PlayerSize.waveFrame,
                ),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: WavePainter(_wave, moving: playing && !still),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (sentence != null) ...[
          const SizedBox(height: ShravyaSpace.xxl),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ShravyaSpace.screen,
            ),
            child: Text(
              sentence,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: shravyaStyle(
                family: ShravyaFonts.body,
                size: ShravyaText.body,
                weight: 400,
                color: PlayerColors.textSoft,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The bars' scale: 0.35 to 1 while moving, 0.6 at rest.
double barScale(int i, double t, {required bool moving}) {
  if (!moving) return 0.6;
  const half = 1.1;
  final delay = (i * 0.13) % half;
  var x = ((t * half * 2 - delay) / half) % 2;
  if (x < 0) x += 2;
  final tri = x < 1 ? x : 2 - x;
  return 0.35 + 0.65 * Curves.easeInOut.transform(tri);
}

class WavePainter extends CustomPainter {
  WavePainter(this.wave, {required this.moving}) : super(repaint: wave);

  final Animation<double> wave;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final centre = size.center(Offset.zero);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PlayerColors.line;
    canvas
      ..drawCircle(centre, side / 2 - 0.5, ring)
      ..drawCircle(centre, side / 2 - side * 26 / 220, ring);
    // The mockup's sizes are for a 220 frame.
    final k = side / PlayerSize.waveFrame;
    const bars = PlayerSize.waveBars;
    const w = PlayerSize.waveBarWidth, gap = PlayerSize.waveBarGap;
    final total = (bars.length * w + (bars.length - 1) * gap) * k;
    var x = centre.dx - total / 2;
    for (var i = 0; i < bars.length; i++) {
      final h = bars[i] * k * barScale(i, wave.value, moving: moving);
      final paint = Paint()
        ..color = i >= 8 && i <= 12 ? PlayerColors.amber : PlayerColors.wave;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, centre.dy - h / 2, w * k, h),
          Radius.circular(3 * k),
        ),
        paint,
      );
      x += (w + gap) * k;
    }
  }

  @override
  bool shouldRepaint(WavePainter old) => old.moving != moving;
}
