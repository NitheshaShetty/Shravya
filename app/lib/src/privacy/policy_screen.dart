// The privacy policy, shown from the copy bundled with the app (ST-25 spec
// 4.2, plan 3.3): offline, no browser, no internet.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'policy_text.dart';

/// Where the policy is published, for the stores (spec 4.5).
const privacyPolicyUrl =
    'https://github.com/NitheshaShetty/Shravya/blob/main/docs/privacy-policy.md';

/// The bundled policy's Markdown; tests give their own.
final policyMarkdownProvider = FutureProvider<String>(
  (ref) => rootBundle.loadString('assets/privacy_policy.md'),
);

class PolicyScreen extends ConsumerWidget {
  const PolicyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final markdown = ref.watch(policyMarkdownProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyPolicyTitle)),
      body: SafeArea(
        top: false,
        child: switch (markdown) {
          AsyncData(:final value) => _PolicyBody(parsePolicy(value)),
          // Never expected: the policy ships with the app (spec 7).
          AsyncError() => const _PolicyBody([]),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

class _PolicyBody extends StatelessWidget {
  const _PolicyBody(this.blocks);

  final List<PolicyBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final effective = policyEffective(blocks);
    // The title is in the app bar; the header bullets (effective,
    // publisher, contact) stay, as the policy shows them.
    final shown = [
      for (final b in blocks)
        if (!(b is PolicyHeading && b.level == 1)) b,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ShravyaSpace.screen,
        ShravyaSpace.s,
        ShravyaSpace.screen,
        ShravyaSpace.screen,
      ),
      children: [
        for (final b in shown) _block(context, b),
        const SizedBox(height: ShravyaSpace.xl),
        if (effective != null)
          Text(l10n.privacyEffective(effective), style: text.bodySmall),
        const SizedBox(height: ShravyaSpace.s),
        Text(l10n.privacyLinkLabel, style: text.bodySmall),
        // Selectable, so it can be copied; 48 dp high, as any touch target.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
          child: SelectableText(
            privacyPolicyUrl,
            style: text.bodySmall!.copyWith(color: colors.accentText),
          ),
        ),
      ],
    );
  }

  Widget _block(BuildContext context, PolicyBlock b) {
    final text = Theme.of(context).textTheme;
    TextSpan spans(TextStyle style) => TextSpan(
      style: style,
      children: [
        for (final s in b.spans)
          TextSpan(text: s.text, style: s.bold ? withWeight(style, 700) : null),
      ],
    );
    return switch (b) {
      PolicyHeading(:final level) => Padding(
        padding: const EdgeInsets.only(
          top: ShravyaSpace.xl,
          bottom: ShravyaSpace.s,
        ),
        child: Semantics(
          header: true,
          child: Text.rich(
            spans(level <= 2 ? text.titleMedium! : text.titleSmall!),
          ),
        ),
      ),
      PolicyParagraph() => Padding(
        padding: const EdgeInsets.only(bottom: ShravyaSpace.m),
        child: Text.rich(spans(text.bodyLarge!)),
      ),
      PolicyBullet() => Padding(
        padding: const EdgeInsets.only(bottom: ShravyaSpace.s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Text('•  ', style: text.bodyLarge)),
            Expanded(child: Text.rich(spans(text.bodyLarge!))),
          ],
        ),
      ),
    };
  }
}
