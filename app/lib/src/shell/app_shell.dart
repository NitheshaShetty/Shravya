// The frame around every tab: the bottom bar, the Android back button, and
// tap-again-to-top (spec 4.2, plan 4.4).
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../reading/reading_controller.dart';
import '../voices/sample.dart';
import 'tab_scroll.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(WidgetRef ref, BuildContext context, int index) {
    if (index == navigationShell.currentIndex) {
      final controller = ref.read(
        tabScrollControllersProvider,
      )[AppTab.values[index]]!;
      scrollToTop(
        controller,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
      );
      return;
    }
    // A voice sample stops when its tab is left (ST-12 spec 4.2), and so
    // does reading (ST-13 spec Q3).
    ref.read(sampleProvider.notifier).stop();
    ref.read(readingProvider.notifier).stop();
    navigationShell.goBranch(index);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final onHome = navigationShell.currentIndex == AppTab.home.index;

    final labels = [
      l10n.tabHome,
      l10n.tabLibrary,
      l10n.tabVoices,
      l10n.tabSettings,
    ];
    const icons = [
      'assets/icons/home.svg',
      'assets/icons/library.svg',
      'assets/icons/voices.svg',
      'assets/icons/settings.svg',
    ];

    Widget icon(int i, Color color) => SvgPicture.asset(
      icons[i],
      width: ShravyaSize.tabIcon,
      height: ShravyaSize.tabIcon,
      excludeFromSemantics: true,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsStyle(Theme.of(context).brightness),
      child: PopScope(
        // On Home, back leaves the app. On another tab, it goes to Home.
        canPop: onHome,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          ref.read(sampleProvider.notifier).stop();
          ref.read(readingProvider.notifier).stop();
          navigationShell.goBranch(AppTab.home.index);
        },
        child: Scaffold(
          body: navigationShell,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.border)),
            ),
            // Labels grow with the phone's text size, up to 1.5 times, so
            // the 4 tabs always fit.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: ShravyaSize.tabLabelMaxScale,
              child: NavigationBar(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: (i) => _onTap(ref, context, i),
                destinations: [
                  for (var i = 0; i < labels.length; i++)
                    NavigationDestination(
                      icon: icon(i, colors.textSecondary),
                      selectedIcon: icon(i, colors.accentText),
                      label: labels[i],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
