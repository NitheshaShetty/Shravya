// The app's speech engine at start-up (ST-29 plan 1): the phone's engine
// and the natural one, behind one router.
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../privacy/backup_exclusion.dart';
import '../voices/voice_engine.dart';
import 'clip_player.dart';
import 'natural_engine.dart';
import 'pack_store.dart';
import 'routing_engine.dart';
import 'synth_worker.dart';

/// The packs' folder and the router. Speech files left from a closed app
/// are removed.
Future<(PackStore, VoiceEngine, NaturalEngine)> openVoiceEngine() async {
  final support = await getApplicationSupportDirectory();
  final temp = await getTemporaryDirectory();
  final packs = PackStore(Directory('${support.path}/voices'));
  // Out of iPhone backups, as documents (Android: the backup rules).
  await packs.root.create(recursive: true);
  await BackupExclusion().exclude(packs.root);
  final speech = Directory('${temp.path}/speech');
  try {
    if (speech.existsSync()) speech.deleteSync(recursive: true);
  } on Object {
    // Old files only take some space; they are cleared next time.
  }
  final natural = NaturalEngine(
    maker: IsolateSpeechMaker(packs.root.path),
    player: JustAudioClips(),
    speechDir: speech,
    installed: packs.installed,
  );
  return (
    packs,
    RoutingEngine(FlutterTtsEngine(), natural) as VoiceEngine,
    natural,
  );
}
