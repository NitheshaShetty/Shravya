// A document's voice in the preview (ST-12 spec 4.4 to 4.6, plan 3.6): the
// voice row with "Change", and the screen that changes it for this
// document only.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart' show GoRouterHelper;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../natural/pack_card.dart';
import '../reading/speed.dart';
import '../router.dart';
import '../theme/tokens.dart';
import 'choose_voice.dart';
import 'get_voices.dart';
import 'sample.dart';
import 'saved_voice.dart';
import 'voice_info.dart';
import 'voice_list.dart';
import 'voice_state.dart';

/// "Aditi · English (India)" and "Change", above the "Start from" card.
class DocumentVoiceRow extends ConsumerWidget {
  const DocumentVoiceRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final async = ref.watch(documentVoiceProvider);
    if (async.isLoading && !async.hasValue) {
      return Text(l10n.voicesLoading, style: text.bodyMedium);
    }
    final d = async.value;
    if (d == null && !async.hasError) return const SizedBox.shrink();
    final voice = d?.voice;
    if (voice == null) return const NoVoices();
    final label = voiceLabel(l10n, voice);
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    // A natural voice in the document's language, not on the phone yet
    // (ST-29 spec 4.2): offered here, unless one is already chosen.
    final language = languageOf(d!.language);
    final offer = voice.natural
        ? null
        : ref
              .watch(voicesProvider)
              .value
              ?.toGet
              .where((v) => v.languageCode == language)
              .firstOrNull;
    final notes = <Widget>[
      if (d.missing case final gone?) ...[
        Text(l10n.voicesMissing(gone.name, label), style: text.bodyLarge),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, ShravyaSize.minTouch),
            ),
            onPressed: () => context.push(Routes.previewVoice),
            child: Text(l10n.voicesChooseAnother),
          ),
        ),
      ],
      if (d.reason == ChoiceReason.noLanguageVoice) ...[
        Text(
          l10n.previewNoLanguageVoice(languageWords(d.language)),
          style: text.bodyLarge,
        ),
        if (ios)
          Text(l10n.voicesIosDirections, style: text.bodyLarge)
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, ShravyaSize.minTouch),
              ),
              onPressed: () => ref.read(getVoicesProvider)(),
              child: Text(
                l10n.previewGetLanguageVoice(languageWords(d.language)),
              ),
            ),
          ),
      ],
      if (offer != null) ...[
        const SizedBox(height: ShravyaSpace.s),
        PackCard(pack: offer.raw.natural!.pack, languages: {language}),
      ],
    ];
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShravyaRadii.medium),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ShravyaSpace.l,
          ShravyaSpace.s,
          ShravyaSpace.s,
          ShravyaSpace.s,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.previewVoiceSpeed(
                      // A numbered voice's name already says its language.
                      voice.readableName == null
                          ? label
                          : l10n.previewVoiceLine(label, voice.language),
                      speedLabel(ref.watch(speedProvider)),
                    ),
                    style: text.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Semantics(
                  container: true,
                  button: true,
                  label: l10n.previewVoiceChangeLabel(label),
                  excludeSemantics: true,
                  onTap: () => context.push(Routes.previewVoice),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(
                        ShravyaSize.minTouch,
                        ShravyaSize.minTouch,
                      ),
                    ),
                    onPressed: () => context.push(Routes.previewVoice),
                    child: Text(l10n.previewVoiceChange),
                  ),
                ),
              ],
            ),
            if (notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(
                  right: ShravyaSpace.s,
                  bottom: ShravyaSpace.s,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: notes,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The voice list for this document (spec 4.4): filtered to its language;
/// choosing sets its voice and goes back. The default stays as it is.
class DocumentVoiceScreen extends ConsumerStatefulWidget {
  const DocumentVoiceScreen({super.key});

  @override
  ConsumerState<DocumentVoiceScreen> createState() =>
      _DocumentVoiceScreenState();
}

class _DocumentVoiceScreenState extends ConsumerState<DocumentVoiceScreen> {
  late final SampleController _sample;

  @override
  void initState() {
    super.initState();
    _sample = ref.read(sampleProvider.notifier);
  }

  @override
  void dispose() {
    // A sample stops when the screen is left (spec 4.2). Providers can't
    // change while the tree is being torn down, so just after.
    final sample = _sample;
    Future.microtask(sample.stop);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final d = ref.watch(documentVoiceProvider).value;
    final phone = ref.watch(phoneLocaleProvider);
    final language = d == null || d.language == 'unknown' ? phone : d.language;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.documentVoiceTitle)),
      body: SafeArea(
        top: false,
        child: VoicePicker(
          header: const [],
          preferredLanguage: language,
          marked: d?.voice,
          markLabel: l10n.voicesThisDocumentTag,
          onChoose: (voice, label) {
            ref
                .read(ownVoiceProvider.notifier)
                .choose(SavedVoice.of(voice, label));
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}
