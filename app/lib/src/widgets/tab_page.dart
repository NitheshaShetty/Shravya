// The common layout of a tab screen: a scrolling column with the screen's
// side padding, using the tab's own scroll controller (plan 4.5).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../shell/tab_scroll.dart';
import '../theme/tokens.dart';

class TabPage extends ConsumerWidget {
  const TabPage({super.key, required this.tab, required this.children});

  final AppTab tab;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(tabScrollControllersProvider)[tab]!;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: controller,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              ShravyaSpace.screen,
              ShravyaSpace.l,
              ShravyaSpace.screen,
              ShravyaSpace.screen,
            ),
            sliver: SliverList.separated(
              itemCount: children.length,
              itemBuilder: (context, i) => children[i],
              separatorBuilder: (context, i) =>
                  const SizedBox(height: ShravyaSpace.xl),
            ),
          ),
        ],
      ),
    );
  }
}

/// A screen title, as a heading for screen readers.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.headlineLarge),
    );
  }
}

/// A small label above a section, in capitals.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: text,
      excludeSemantics: true,
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium,
      ),
    );
  }
}

/// A card with one line, for a tab whose story isn't built yet.
class PlaceholderCard extends StatelessWidget {
  const PlaceholderCard(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(ShravyaSpace.xl),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(ShravyaRadii.medium),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyLarge!
            .copyWith(color: colors.textSecondary),
      ),
    );
  }
}
