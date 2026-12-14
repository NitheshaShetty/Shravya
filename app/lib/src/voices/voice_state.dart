// The voices' state (ST-12 plan 3.5): the engine, the voice list, the
// default voice, and the open document's voice.
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show AppLifecycleListener;

import '../library/library_lines.dart';
import '../import/import_controller.dart';
import '../natural/natural_engine.dart' show naturalRawVoice;
import '../natural/pack_state.dart';
import '../preview/preview_controller.dart';
import 'choose_voice.dart';
import 'saved_voice.dart';
import 'voice_engine.dart';
import 'voice_info.dart';

/// The phone's speech engine. Tests override it with a fake.
final voiceEngineProvider = Provider<VoiceEngine>((ref) => FlutterTtsEngine());

/// The phone's language and region, such as `en-IN`. Tests override it.
final phoneLocaleProvider = Provider<String>(
  (ref) => PlatformDispatcher.instance.locale.toLanguageTag(),
);

/// The installed voices, named, and the phone's own default voice.
class VoiceList {
  const VoiceList(this.voices, [this.phoneDefault, this.toGet = const []]);
  final List<VoiceInfo> voices;
  final RawVoice? phoneDefault;

  /// Natural voices whose pack isn't on the phone yet (ST-29 spec 4.1):
  /// shown in the list with "Get the voice pack", never chosen.
  final List<VoiceInfo> toGet;
}

/// No automatic retry: an engine error is shown, and the list is read
/// again when the app comes back to the front.
final voicesProvider = AsyncNotifierProvider<VoicesNotifier, VoiceList>(
  VoicesNotifier.new,
  retry: (_, _) => null,
);

/// Reads the voice list, and reads it again when the app comes back to the
/// front: a voice installed in the phone's settings then shows up (spec
/// 4.6).
class VoicesNotifier extends AsyncNotifier<VoiceList> {
  @override
  Future<VoiceList> build() async {
    final listener = AppLifecycleListener(onResume: reload);
    ref.onDispose(listener.dispose);
    return _read();
  }

  Future<VoiceList> _read() async {
    final engine = ref.read(voiceEngineProvider);
    final raw = await engine.voices();
    final store = ref.read(packStoreProvider);
    final have = {for (final v in raw) v.id};
    final toGet = [
      for (final v in ref.read(naturalOfferProvider))
        if (!have.contains(v.id) && !store.installed(v.pack))
          naturalRawVoice(v),
    ];
    return VoiceList(nameVoices(raw), await engine.phoneDefault(), [
      for (final v in nameVoices(toGet)) v.toGet(),
    ]);
  }

  /// Reads the list again, keeping the old one on screen meanwhile.
  Future<void> reload() async {
    final next = await AsyncValue.guard(_read);
    if (ref.mounted) state = next;
  }
}

/// Natural voices that stopped this session (ST-29 spec 7): reading uses
/// the phone's voice instead until the person chooses one of them again.
final stoppedNaturalProvider = NotifierProvider<StoppedNatural, Set<String>>(
  StoppedNatural.new,
);

class StoppedNatural extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String id) => state = {...state, id};

  void forget(String id) {
    if (state.contains(id)) state = {...state}..remove(id);
  }
}

final defaultVoiceProvider = NotifierProvider<DefaultVoice, SavedVoice?>(
  DefaultVoice.new,
);

/// The default voice (spec 4.3); null until the user chooses one.
class DefaultVoice extends Notifier<SavedVoice?> {
  @override
  SavedVoice? build() => ref.read(defaultVoiceStoreProvider).initial;

  Future<void> choose(SavedVoice voice) async {
    state = voice;
    ref.read(stoppedNaturalProvider.notifier).forget(voice.id);
    try {
      await ref.read(defaultVoiceStoreProvider).save(voice);
    } on Object {
      // Kept for this session only.
    }
  }
}

final ownVoiceProvider = AsyncNotifierProvider<OwnVoice, SavedVoice?>(
  OwnVoice.new,
  retry: (_, _) => null,
);

/// The open document's own voice, from `voice.json` (spec 4.4).
class OwnVoice extends AsyncNotifier<SavedVoice?> {
  @override
  Future<SavedVoice?> build() async {
    final id = ref.watch(readyImportIdProvider);
    if (id == null) return null;
    try {
      return await ref.read(importStoreProvider).folder(id).readVoice();
    } on Object {
      return null; // No folder to read: no choice of its own.
    }
  }

  /// Sets this document's voice; the default stays as it is.
  Future<void> choose(SavedVoice voice) async {
    state = AsyncData(voice);
    ref.read(stoppedNaturalProvider.notifier).forget(voice.id);
    final id = ref.read(readyImportIdProvider);
    if (id == null) return;
    try {
      await ref.read(importStoreProvider).folder(id).writeVoice(voice);
    } on Object {
      // Kept for this session only.
    }
    // The Library's line for it reads the voice again (ST-18).
    ref.invalidate(libraryFactsProvider(id));
  }
}

/// The voice a document will be read with, and what the preview says about
/// it.
class DocumentVoice {
  const DocumentVoice({
    required this.voice,
    required this.language,
    this.own = false,
    this.reason,
    this.missing,
  });

  /// Null only when the phone has no voices.
  final VoiceInfo? voice;

  /// The document's language (ST-01), `unknown` when not known.
  final String language;

  /// The user chose this voice for this document.
  final bool own;

  /// How the voice was chosen when it isn't the document's own.
  final ChoiceReason? reason;

  /// A saved voice that is no longer on the phone (spec 4.6).
  final SavedVoice? missing;
}

/// Works out a document's voice (spec 4.4 to 4.6): its own voice if it is
/// still on the phone, otherwise the automatic choice. A missing own voice
/// is reported; so is a missing default voice that would have been used.
DocumentVoice documentVoice({
  required VoiceList list,
  required String language,
  SavedVoice? own,
  SavedVoice? defaultVoice,
  String? phoneLocale,
}) {
  final found = own?.findIn(list.voices);
  if (found != null) {
    return DocumentVoice(voice: found, language: language, own: true);
  }
  final choice = chooseVoice(
    voices: list.voices,
    documentLanguage: language,
    defaultVoice: defaultVoice?.key,
    phoneDefault: list.phoneDefault,
    phoneLocale: phoneLocale,
  );
  SavedVoice? missing = own;
  if (missing == null &&
      defaultVoice != null &&
      defaultVoice.findIn(list.voices) == null &&
      (language == 'unknown' ||
          languageOf(defaultVoice.locale) == languageOf(language))) {
    missing = defaultVoice;
  }
  return DocumentVoice(
    voice: choice.voice,
    language: language,
    reason: choice.reason,
    missing: missing,
  );
}

/// The open document's voice.
final documentVoiceProvider = FutureProvider<DocumentVoice?>(
  retry: (_, _) => null,
  (ref) async {
    final doc = await ref.watch(previewDocumentProvider.future);
    if (doc == null) return null;
    final list = await ref.watch(voicesProvider.future);
    final own = await ref.watch(ownVoiceProvider.future);
    return documentVoice(
      list: list,
      language: doc.map.language,
      own: own,
      defaultVoice: ref.watch(defaultVoiceProvider),
      phoneLocale: ref.watch(phoneLocaleProvider),
    );
  },
);

/// For the Voices tab: the default voice is saved but no longer on the
/// phone. [instead] is what new documents in the phone's language get.
class MissingDefault {
  const MissingDefault(this.saved, this.instead);
  final SavedVoice saved;
  final VoiceInfo? instead;
}

MissingDefault? missingDefault({
  required VoiceList list,
  SavedVoice? defaultVoice,
  String? phoneLocale,
}) {
  if (defaultVoice == null || defaultVoice.findIn(list.voices) != null) {
    return null;
  }
  final choice = chooseVoice(
    voices: list.voices,
    documentLanguage: phoneLocale ?? 'unknown',
    phoneDefault: list.phoneDefault,
    phoneLocale: phoneLocale,
  );
  return MissingDefault(defaultVoice, choice.voice);
}
