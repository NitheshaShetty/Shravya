// Voices (placeholder until ST-12).
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/tab_scroll.dart';
import '../widgets/tab_page.dart';

class VoicesScreen extends StatelessWidget {
  const VoicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      tab: AppTab.voices,
      children: [
        ScreenTitle(l10n.voicesTitle),
        PlaceholderCard(l10n.voicesPlaceholder),
      ],
    );
  }
}
