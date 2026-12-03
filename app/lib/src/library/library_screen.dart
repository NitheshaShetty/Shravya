// Library (placeholder until ST-18).
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/tab_scroll.dart';
import '../widgets/tab_page.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      tab: AppTab.library,
      children: [
        ScreenTitle(l10n.libraryTitle),
        PlaceholderCard(l10n.libraryPlaceholder),
      ],
    );
  }
}
