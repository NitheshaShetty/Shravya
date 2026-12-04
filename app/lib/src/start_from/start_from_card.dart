// The "Start from" card's state (ST-11 spec 4.1 to 4.5, plan 3.5): the tab,
// the chosen section, the typed pages and the stop option. It builds an
// ST-01 scope and resolves it, so the card can show where it really starts
// and whether there is anything to read.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shravya_contracts/shravya_contracts.dart';

import '../preview/preview_controller.dart';
import '../preview/preview_document.dart';
import 'page_input.dart';
import 'section_facts.dart';

enum CardTab { section, page }

/// What resolving the card's scope gave.
sealed class CardResult {
  const CardResult();
}

/// Nothing to resolve yet (bad or empty input), or resolving now: the button
/// is disabled.
final class CardWaiting extends CardResult {
  const CardWaiting();
}

/// The scope resolved: the button can keep it.
final class CardReady extends CardResult {
  const CardReady(this.scope, this.resolved);
  final Scope scope;
  final ResolvedScope resolved;
}

/// "No text to read from page N on." (spec 5)
final class CardNoTextFrom extends CardResult {
  const CardNoTextFrom(this.page);
  final int page;
}

/// "Nothing to read in this part." (spec 5)
final class CardNothing extends CardResult {
  const CardNothing();
}

class CardState {
  const CardState({
    required this.tab,
    this.section,
    this.start = '',
    this.end = '',
    this.stop = false,
    this.endTyped = false,
    this.result = const CardWaiting(),
  });

  final CardTab tab;

  /// The chosen section's id (Section tab).
  final String? section;

  /// The typed start and end pages (Page tab), as typed.
  final String start;
  final String end;

  /// "Play only this section, then stop" or "Stop at page".
  final bool stop;

  /// The user typed an end page; until then it follows the start page.
  final bool endTyped;

  final CardResult result;

  CardState copyWith({
    CardTab? tab,
    String? section,
    String? start,
    String? end,
    bool? stop,
    bool? endTyped,
    CardResult? result,
  }) => CardState(
    tab: tab ?? this.tab,
    section: section ?? this.section,
    start: start ?? this.start,
    end: end ?? this.end,
    stop: stop ?? this.stop,
    endTyped: endTyped ?? this.endTyped,
    result: result ?? this.result,
  );
}

/// How long the card waits after typing before it resolves (plan 3.5).
/// Tests set it to zero.
final cardPauseProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 300),
);

final startFromCardProvider = NotifierProvider<StartFromCard, CardState>(
  StartFromCard.new,
);

class StartFromCard extends Notifier<CardState> {
  Timer? _timer;
  int _generation = 0;

  @override
  CardState build() {
    ref.watch(readyImportIdProvider); // A new import starts afresh.
    ref.watch(previewDocumentProvider); // And once its text is open.
    ref.onDispose(() => _timer?.cancel());
    final map = _map;
    final hasSections = map != null && map.sections.isNotEmpty;
    final first = CardState(
      tab: hasSections ? CardTab.section : CardTab.page,
      section: hasSections ? map.sections.first.id : null,
    );
    if (hasSections) _later(first);
    return first;
  }

  PreviewDocument? get _doc => ref.read(previewDocumentProvider).value;
  Manifest? get _map => _doc?.map;

  /// The page check for the typed pages (Page tab).
  PageCheck pageCheck([CardState? s]) {
    final c = s ?? state;
    return checkPages(c.start, c.stop ? c.end : null, _map?.totals.pages ?? 0);
  }

  void showTab(CardTab tab) => _set(state.copyWith(tab: tab));

  void chooseSection(String id) => _set(state.copyWith(section: id));

  void typeStart(String text) {
    _set(state.copyWith(start: text));
    if (state.stop && !state.endTyped) unawaited(_followStart());
  }

  void typeEnd(String text) => _set(state.copyWith(end: text, endTyped: true));

  void setStop(bool on) {
    _set(state.copyWith(stop: on));
    if (on && !state.endTyped) unawaited(_followStart());
  }

  /// Until the user types an end page, it follows the start page: the end
  /// of its section, or the last page (spec 4.3).
  Future<void> _followStart() async {
    final doc = _doc;
    final start = state.start;
    final page = wholeNumber(start);
    if (doc == null || page == null || page < 1 || page > doc.pageCount) {
      _set(state.copyWith(end: ''));
      return;
    }
    final section = sectionAt(doc.map, page);
    var end = doc.pageCount;
    if (section != null) {
      try {
        end = await sectionEndPage(doc.map, PreviewChunkSource(doc), section);
      } on StateError {
        // A broken chunk: offer the last page.
      }
    }
    if (state.start != start || state.endTyped || !state.stop) return;
    _set(state.copyWith(end: '${end < page ? page : end}'));
  }

  /// The scope the card describes now, or null when the input isn't valid.
  Scope? scopeFor(CardState s) {
    switch (s.tab) {
      case CardTab.section:
        final id = s.section;
        if (id == null) return null;
        return s.stop
            ? SectionOnlyScope(id)
            : StartFromScope(SectionTarget(id));
      case CardTab.page:
        return switch (pageCheck(s)) {
          PagesOk(:final start, :final end) when end != null => PageRangeScope(
            start,
            end,
          ),
          PagesOk(:final start) => StartFromScope(PageTarget(start)),
          _ => null,
        };
    }
  }

  void _set(CardState next) {
    state = next.copyWith(result: const CardWaiting());
    _later(state);
  }

  void _later(CardState s) {
    _timer?.cancel();
    final generation = ++_generation;
    final scope = scopeFor(s);
    if (scope == null) return;
    final pause = ref.read(cardPauseProvider);
    _timer = Timer(pause, () => _resolve(scope, generation));
  }

  Future<void> _resolve(Scope scope, int generation) async {
    final doc = _doc;
    if (doc == null) return;
    CardResult result;
    try {
      result = CardReady(
        scope,
        await resolveScope(doc.map, PreviewChunkSource(doc), scope),
      );
    } on ScopeError {
      result = switch (scope) {
        StartFromScope(target: PageTarget(:final page)) => CardNoTextFrom(page),
        _ => const CardNothing(),
      };
    } on StateError {
      result = const CardNothing(); // A broken chunk: nothing to offer.
    }
    if (generation != _generation) return; // The input changed meanwhile.
    state = state.copyWith(result: result);
  }

  /// Keeps the card's scope in the preview (spec 4.4).
  Future<void> choose() async {
    final r = state.result;
    if (r is! CardReady) return;
    await ref
        .read(previewControllerProvider.notifier)
        .choose(r.scope, r.resolved, jump: true);
  }
}
