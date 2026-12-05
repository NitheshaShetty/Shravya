// The player's Text view: the text around the place, with the sentence
// being read highlighted and kept in view (ST-14 spec 4.3, plan 3.7).
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import '../reading/reading_controller.dart';
import '../reading/speech_chunk.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The spoken blocks around [block]: one before it, it, and two after.
final nearbyBlocksProvider = FutureProvider.family<List<Block>, String>((
  ref,
  block,
) async {
  final doc = ref.watch(previewDocumentProvider).value;
  final page = pageOfBlockId(block);
  if (doc == null || page == null) return const [];
  final source = PreviewChunkSource(doc);
  final all = <Block>[
    for (final p in [page - 1, page, page + 1])
      ...(await source.blocksForPage(p))
          .where((b) => b.isSpoken && b.text.trim().isNotEmpty),
  ];
  final i = all.indexWhere((b) => b.id == block);
  if (i < 0) return const [];
  return all.sublist(math.max(0, i - 1), math.min(all.length, i + 3));
});

/// The sentence of [block] that holds [offset], as a range of its text.
(int, int) sentenceRange(Block block, int offset) {
  final starts = sentenceStartsIn(block.text, block.kind);
  var start = 0;
  var end = block.text.length;
  for (final s in starts) {
    if (s <= offset) {
      start = s;
    } else {
      end = s;
      break;
    }
  }
  return (start, end);
}

/// The place the player shows: where reading is, or where it will start.
Position? playerPlace(WidgetRef ref) =>
    ref.watch(readingProvider.select((s) => s.position)) ??
    ref.watch(previewControllerProvider.select((s) => s.resolved?.start));

class TextPanel extends ConsumerStatefulWidget {
  const TextPanel({super.key});

  @override
  ConsumerState<TextPanel> createState() => _TextPanelState();
}

class _TextPanelState extends ConsumerState<TextPanel> {
  final _scroll = ScrollController();
  final _current = GlobalKey();

  /// Off after the user scrolls, until the next sentence (spec 4.3).
  bool _following = true;
  String? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls so the highlighted sentence is near the top of the panel.
  void _reveal((int, int) range) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_following || !_scroll.hasClients) return;
      final paragraph = _current.currentContext?.findRenderObject();
      if (paragraph is! RenderParagraph || !paragraph.attached) return;
      final viewport = RenderAbstractViewport.maybeOf(paragraph);
      if (viewport == null) return;
      final blockTop = viewport.getOffsetToReveal(paragraph, 0).offset;
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: range.$1, extentOffset: range.$2),
      );
      final top = boxes.isEmpty ? 0.0 : boxes.first.top;
      final target = (blockTop + top - ShravyaSpace.xl).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if ((target - _scroll.offset).abs() < 1) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final at = playerPlace(ref);
    final blocks = at == null
        ? const <Block>[]
        : ref.watch(nearbyBlocksProvider(at.block)).value ?? const <Block>[];
    final text = Theme.of(context).textTheme;
    final style = shravyaStyle(
      family: ShravyaFonts.body,
      size: PlayerSize.sentence,
      weight: 400,
      color: PlayerColors.textDim,
      height: 1.6,
    );
    (int, int)? range;
    final children = <Widget>[];
    for (final b in blocks) {
      final current = b.id == at?.block;
      final spans = <InlineSpan>[];
      if (current) {
        final r = range = sentenceRange(b, at!.offset);
        spans
          ..add(TextSpan(text: b.text.substring(0, r.$1)))
          ..add(
            TextSpan(
              text: b.text.substring(r.$1, r.$2),
              style: const TextStyle(
                color: PlayerColors.text,
                backgroundColor: PlayerColors.accent,
              ),
            ),
          )
          ..add(TextSpan(text: b.text.substring(r.$2)));
      } else {
        spans.add(TextSpan(text: b.text));
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: ShravyaSpace.s),
          child: Text.rich(
            TextSpan(children: spans),
            key: current ? _current : null,
            style: b.kind == BlockKind.heading ? withWeight(style, 700) : style,
          ),
        ),
      );
    }
    final key = at == null ? null : '${at.block}:${range?.$1}';
    if (key != null && key != _shown) {
      _shown = key;
      _following = true;
      if (range != null) _reveal(range);
    }
    // No rounded clip (it cost raster time on the Nord, E2): the text
    // scrolls inside the panel's padding, so it never reaches the corners.
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.screen),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: PlayerColors.panel,
            borderRadius: BorderRadius.circular(ShravyaSpace.xl),
          ),
          child: Padding(
            padding: const EdgeInsets.all(ShravyaSpace.xl),
            child: NotificationListener<UserScrollNotification>(
              onNotification: (n) {
                if (n.direction != ScrollDirection.idle) _following = false;
                return false;
              },
              child: SingleChildScrollView(
                controller: _scroll,
                child: DefaultTextStyle(
                  style: text.bodyLarge!,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
