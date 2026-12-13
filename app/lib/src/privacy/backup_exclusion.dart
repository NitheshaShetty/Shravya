// Keeps the imported documents out of iCloud and computer backups on an
// iPhone (ST-25 spec 4.3.2, plan 3.6). Android uses backup rules in the
// manifest instead, so nothing is done there.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BackupExclusion {
  BackupExclusion({
    this.channel = const MethodChannel('app.shravya/backup'),
    bool? iOS,
  }) : _iOS = iOS ?? defaultTargetPlatform == TargetPlatform.iOS;

  final MethodChannel channel;
  final bool _iOS;

  /// Marks [dir] "do not back up". Never throws: a failed mark must not
  /// stop the app.
  Future<void> exclude(Directory dir) async {
    if (!_iOS) return;
    try {
      await channel.invokeMethod<void>('excludeFromBackup', dir.path);
    } on Object {
      // The documents may then be in the backup; the app still works.
    }
  }
}
