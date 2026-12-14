import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'l10n/app_localizations.dart';
import 'src/background/audio_focus.dart';
import 'src/background/media_controls.dart';
import 'src/background/silence.dart';
import 'src/player/player_view.dart';
import 'src/app.dart';
import 'src/app_info.dart';
import 'src/import/import_controller.dart';
import 'src/import/import_store.dart';
import 'src/library/library.dart';
import 'src/library/library_view.dart';
import 'src/library/library_store.dart';
import 'src/natural/natural_setup.dart';
import 'src/natural/catalog.dart';
import 'src/natural/pack_state.dart';
import 'src/resume/kept_document.dart';
import 'src/theme/app_theme.dart';
import 'src/theme/fonts.dart';
import 'src/reading/speed.dart';
import 'src/theme/theme_choice.dart';
import 'src/voices/saved_voice.dart';
import 'src/voices/voice_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  registerFontLicences();

  // Read the saved theme before the first frame, so it never flashes.
  final store = await PrefsThemeChoiceStore.open();
  final voiceStore = await PrefsDefaultVoiceStore.open();
  final speedStore = await PrefsSpeedStore.open();
  final viewStore = await PrefsPlayerViewStore.open();
  final sortStore = await PrefsLibrarySortStore.open();
  final version = await _version();
  final media = await _mediaControls();

  // The document kept from the last run opens again (ST-17 plan 3.1);
  // other imports left over from a closed app are dropped (ST-09 4.7).
  final imports = await ImportStore.open();
  // The library (ST-18): every document, and the one open when the app
  // closed.
  final library = await imports.load();
  final kept = library.open;
  // The phone's voices and the natural ones (ST-29).
  final (packs, engine, natural) = await openVoiceEngine();

  // Status bar icons match the saved theme from the first frame, before
  // the shell sets them (seen on the Nord, H3).
  final choice = store.initial;
  final phone = WidgetsBinding.instance.platformDispatcher.platformBrightness;
  SystemChrome.setSystemUIOverlayStyle(
    systemBarsStyle(switch (choice) {
      ThemeChoice.light => Brightness.light,
      ThemeChoice.dark => Brightness.dark,
      ThemeChoice.system => phone,
    }),
  );

  runApp(
    ProviderScope(
      overrides: [
        themeChoiceStoreProvider.overrideWithValue(store),
        importStoreProvider.overrideWithValue(imports),
        keptDocumentProvider.overrideWithValue(kept),
        startLibraryProvider.overrideWithValue(library.items),
        defaultVoiceStoreProvider.overrideWithValue(voiceStore),
        voiceEngineProvider.overrideWithValue(engine),
        packStoreProvider.overrideWithValue(packs),
        naturalOfferProvider.overrideWithValue(naturalVoices),
        naturalEngineProvider.overrideWithValue(natural),
        speedStoreProvider.overrideWithValue(speedStore),
        playerViewStoreProvider.overrideWithValue(viewStore),
        librarySortStoreProvider.overrideWithValue(sortStore),
        mediaControlsProvider.overrideWithValue(media),
        if (media.works) ...[
          audioFocusProvider.overrideWithValue(SessionAudioFocus()),
          silenceProvider.overrideWithValue(LoopedSilence()),
        ],
        if (version != null) appVersionProvider.overrideWithValue(version),
      ],
      child: const ShravyaApp(),
    ),
  );
}

/// The lock screen and notification controls (ST-15 plan 3.5). If the
/// media service can't start, the app runs without them.
Future<MediaControls> _mediaControls() async {
  try {
    final l = lookupAppLocalizations(
      basicLocaleListResolution(
        WidgetsBinding.instance.platformDispatcher.locales,
        AppLocalizations.supportedLocales,
      ),
    );
    return await AudioService.init<ShravyaAudioHandler>(
      builder: () => ShravyaAudioHandler(MediaLabels.of(l)),
      config: mediaConfig(l),
    );
  } catch (_) {
    return const NoMediaControls();
  }
}

Future<AppVersion?> _version() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return AppVersion(info.version, info.buildNumber);
  } catch (_) {
    return null;
  }
}
