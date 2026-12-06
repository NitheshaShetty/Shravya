// "Jumped from page 57" with "Return to where you were", under the player's
// header while the Return window is open (ST-16 spec 4.4, plan 3.4).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'go_to.dart';

class JumpedBanner extends ConsumerWidget {
  const JumpedBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final from = ref.watch(goToProvider.select((s) => s.from));
    if (from == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    void back() => ref.read(goToProvider.notifier).returnTo();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ShravyaSpace.screen,
        ShravyaSpace.m,
        ShravyaSpace.screen,
        0,
      ),
      // One item for a screen reader, heard once when it appears: "Jumped
      // from page 57. Return to where you were, button" (spec 4.4.7).
      child: MergeSemantics(
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: PlayerColors.banner,
            borderRadius: BorderRadius.circular(ShravyaRadii.medium),
            child: Padding(
              padding: const EdgeInsets.all(ShravyaSpace.m),
              // Text and button side by side; on two lines when tight.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ShravyaSpace.m,
                runSpacing: ShravyaSpace.s,
                children: [
                  Text(
                    l10n.goToJumpedFrom(from.page),
                    style: text.bodyLarge!.copyWith(
                      color: PlayerColors.bannerText,
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PlayerColors.amber,
                      foregroundColor: PlayerColors.background,
                      minimumSize: const Size(0, ShravyaSize.minTouch),
                      textStyle: text.labelLarge!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: back,
                    child: Text(l10n.goToReturn),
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
