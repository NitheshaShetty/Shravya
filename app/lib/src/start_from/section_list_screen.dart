// All sections of the document, for the "Start from" card (ST-11 spec 4.2,
// Q2). Tapping one chooses it and goes back to the preview.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../preview/preview_controller.dart';
import '../theme/tokens.dart';
import 'start_from_card.dart';
import 'start_from_view.dart';

class SectionListScreen extends ConsumerStatefulWidget {
  const SectionListScreen({super.key});

  @override
  ConsumerState<SectionListScreen> createState() => _SectionListScreenState();
}

class _SectionListScreenState extends ConsumerState<SectionListScreen> {
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final map = ref.watch(previewDocumentProvider).value?.map;
    final chosen = ref.watch(startFromCardProvider.select((s) => s.section));
    final sections = map?.sections ?? const [];
    // Open near the chosen section (rows are about one touch target tall).
    _scroll ??= ScrollController(
      initialScrollOffset:
          (sections.indexWhere((s) => s.id == chosen).clamp(0, 1 << 30) - 2)
              .clamp(0, 1 << 30) *
          ShravyaSize.minTouch,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.startFromAllSectionsTitle)),
      body: SafeArea(
        top: false,
        child: Scrollbar(
          controller: _scroll,
          interactive: true,
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.symmetric(
              horizontal: ShravyaSpace.screen - ShravyaSpace.s,
              vertical: ShravyaSpace.s,
            ),
            itemCount: sections.length,
            itemBuilder: (context, i) {
              final s = sections[i];
              return SectionRow(
                section: s,
                selected: s.id == chosen,
                onTap: () {
                  ref.read(startFromCardProvider.notifier).chooseSection(s.id);
                  Navigator.of(context).pop();
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
