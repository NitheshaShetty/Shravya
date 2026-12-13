// The voice packs on the phone, for the screens (ST-29).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_store.dart';

/// Set at start-up; tests use a folder of their own.
final packStoreProvider = Provider<PackStore>(
  (ref) => PackStore(Directory('${Directory.systemTemp.path}/no-voices')),
);
