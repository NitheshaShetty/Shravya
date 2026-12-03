// The app version, read in main() before the first frame.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class AppVersion {
  const AppVersion(this.version, this.build);

  final String version;
  final String build;
}

/// Overridden in main() from the installed package.
final appVersionProvider = Provider<AppVersion>(
  (ref) => const AppVersion('0.1.0', '1'),
);
