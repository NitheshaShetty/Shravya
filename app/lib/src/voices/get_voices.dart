// "Get more voices" (ST-26 spec 4.2, plan 3.1): opens the speech engine's
// voice download screen, or the phone's speech settings when there is none.
import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'voice_engine.dart';
import 'voice_state.dart';

/// The standard Android action every speech engine can answer with its
/// voice download screen ("Install voice data" in Google's engine).
const installVoicesAction = 'android.speech.tts.engine.INSTALL_TTS_DATA';

/// The phone's Text-to-speech settings (ST-12).
const speechSettingsAction = 'com.android.settings.TTS_SETTINGS';

/// Opens Android screens. Tests use a fake.
abstract class ScreenOpener {
  /// Whether a screen for [action] exists in [package].
  Future<bool> canOpen(String action, {String? package});

  Future<void> open(String action, {String? package});
}

class AndroidScreenOpener implements ScreenOpener {
  const AndroidScreenOpener();

  @override
  Future<bool> canOpen(String action, {String? package}) async =>
      await AndroidIntent(
        action: action,
        package: package,
      ).canResolveActivity() ??
      false;

  @override
  Future<void> open(String action, {String? package}) =>
      AndroidIntent(action: action, package: package).launch();
}

/// What [openVoiceDownload] opened.
enum OpenedScreen { download, settings, none }

/// The steps in plan 3.1: the default engine's download screen when it has
/// one, else the speech settings, else nothing. Never throws.
Future<OpenedScreen> openVoiceDownload(
  VoiceEngine engine,
  ScreenOpener opener,
) async {
  try {
    final package = await engine.defaultEngine();
    if (package != null &&
        await opener.canOpen(installVoicesAction, package: package)) {
      await opener.open(installVoicesAction, package: package);
      return OpenedScreen.download;
    }
  } on Object {
    // Try the settings instead.
  }
  try {
    await opener.open(speechSettingsAction);
    return OpenedScreen.settings;
  } on Object {
    return OpenedScreen.none; // No such screen on this phone.
  }
}

/// The "Get more voices" action (Android). Tests override it.
final getVoicesProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => openVoiceDownload(
        ref.read(voiceEngineProvider),
        const AndroidScreenOpener(),
      ),
);
