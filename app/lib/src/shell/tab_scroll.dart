// One scroll controller per tab, so tapping the open tab can scroll its
// screen back to the top (plan 4.4).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum AppTab { home, library, voices, settings }

final tabScrollControllersProvider = Provider<Map<AppTab, ScrollController>>((
  ref,
) {
  final controllers = {
    for (final tab in AppTab.values) tab: ScrollController(),
  };
  ref.onDispose(() {
    for (final c in controllers.values) {
      c.dispose();
    }
  });
  return controllers;
});

/// Scrolls [controller] to the top: animated, or a jump when the phone asks
/// for less motion.
void scrollToTop(ScrollController controller, {required bool reduceMotion}) {
  if (!controller.hasClients) return;
  if (reduceMotion) {
    controller.jumpTo(0);
  } else {
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }
}
