// The app: both themes, the theme choice, translations and the router.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'background/media_bridge.dart';
import 'natural/pack_state.dart';
import 'resume/place_saver.dart';
import 'router.dart';
import 'sleep/sleep_timer.dart';
import 'theme/app_theme.dart';
import 'theme/theme_choice.dart';

class ShravyaApp extends ConsumerStatefulWidget {
  const ShravyaApp({super.key});

  @override
  ConsumerState<ShravyaApp> createState() => _ShravyaAppState();
}

class _ShravyaAppState extends ConsumerState<ShravyaApp> {
  final GoRouter _router = buildRouter();
  final ThemeData _light = buildTheme(Brightness.light);
  final ThemeData _dark = buildTheme(Brightness.dark);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choice = ref.watch(themeChoiceProvider);
    // The lock screen, notification and interruptions (ST-15).
    ref.watch(mediaBridgeProvider);
    // Saves the place while listening (ST-17).
    ref.watch(placeSaverProvider);
    // Counts with the player closed (ST-19); no rebuild each second.
    ref.listen(sleepTimerProvider, (_, _) {});
    // Loads a natural voice and makes the first pieces before Play (ST-29).
    // Here, not in the tabs: a hidden screen's providers pause, and the
    // player hides the tabs.
    ref.watch(warmNaturalProvider);
    final reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: _light,
      darkTheme: _dark,
      themeMode: choice.mode,
      themeAnimationDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      // English only for now (spec 4.6, Q5).
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _router,
    );
  }
}
