// The Sleep button and its sheet (ST-19 spec 4.1, 4.2, plan 3.5).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../start_from/start_from_view.dart' show PageField;
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'sleep_timer.dart';

/// "14:32", or "1:04:32" from an hour up.
String sleepClock(Duration left) {
  String two(int n) => n.toString().padLeft(2, '0');
  final s = two(left.inSeconds % 60);
  return left.inHours > 0
      ? '${left.inHours}:${two(left.inMinutes % 60)}:$s'
      : '${left.inMinutes}:$s';
}

/// The timer in words, for the screen reader.
String sleepSpoken(AppLocalizations l10n, SleepState s) => switch (s.choice) {
  null => l10n.sleepOffLabel,
  SleepSection() => l10n.sleepSectionLabel,
  SleepMinutes() =>
    s.left.inMinutes < 1
        ? l10n.sleepLastMinuteLabel
        : l10n.sleepLeftLabel(s.left.inMinutes),
};

class SleepButton extends ConsumerWidget {
  const SleepButton({required this.hasSections, super.key});

  final bool hasSections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final s = ref.watch(sleepTimerProvider);
    void open() => showSleepSheet(context, hasSections: hasSections);
    return Semantics(
      container: true,
      button: true,
      label: sleepSpoken(l10n, s),
      excludeSemantics: true,
      onTap: open,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: PlayerColors.text,
          side: const BorderSide(color: PlayerColors.line),
          minimumSize: const Size(96, PlayerSize.optionHeight),
          padding: const EdgeInsets.symmetric(horizontal: ShravyaSpace.m),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ShravyaRadii.small),
          ),
        ),
        onPressed: open,
        icon: const Icon(Icons.bedtime_outlined),
        label: Text(switch (s.choice) {
          null => l10n.sleepButton,
          SleepSection() => l10n.sleepSectionShort,
          SleepMinutes() => sleepClock(s.left),
        }),
      ),
    );
  }
}

Future<void> showSleepSheet(
  BuildContext context, {
  required bool hasSections,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: PlayerColors.background,
  builder: (_) => Theme(
    data: playerTheme(),
    child: SleepSheet(hasSections: hasSections),
  ),
);

class SleepSheet extends ConsumerStatefulWidget {
  const SleepSheet({required this.hasSections, super.key});

  final bool hasSections;

  @override
  ConsumerState<SleepSheet> createState() => _SleepSheetState();
}

class _SleepSheetState extends ConsumerState<SleepSheet> {
  final _minutes = TextEditingController();
  bool _custom = false;

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  void _set(SleepChoice choice) {
    ref.read(sleepTimerProvider.notifier).set(choice);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final s = ref.watch(sleepTimerProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          ShravyaSpace.screen,
          0,
          ShravyaSpace.screen,
          ShravyaSpace.l,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.sleepTitle, style: text.titleLarge),
            ),
            const SizedBox(height: ShravyaSpace.m),
            if (_custom) ..._customField(l10n) else ..._rows(l10n, s),
          ],
        ),
      ),
    );
  }

  List<Widget> _rows(AppLocalizations l10n, SleepState s) {
    final choice = s.choice;
    final custom =
        choice is SleepMinutes && !sleepSteps.contains(choice.minutes);
    return [
      if (choice != null)
        _SleepRow(
          choice is SleepMinutes
              ? l10n.sleepTurnOffLeft(sleepClock(s.left))
              : l10n.sleepTurnOff,
          label: l10n.sleepTurnOff,
          icon: Icons.close,
          onTap: () {
            ref.read(sleepTimerProvider.notifier).turnOff();
            Navigator.of(context).pop();
          },
        ),
      for (final n in sleepSteps)
        _SleepRow(
          l10n.sleepMinutes(n),
          selected: choice == SleepMinutes(n),
          onTap: () => _set(SleepMinutes(n)),
        ),
      if (widget.hasSections)
        _SleepRow(
          l10n.sleepEndOfSection,
          selected: choice is SleepSection,
          onTap: () => _set(const SleepSection()),
        ),
      _SleepRow(
        custom ? l10n.sleepCustomMinutes(choice.minutes) : l10n.sleepCustom,
        selected: custom,
        onTap: () => setState(() => _custom = true),
      ),
    ];
  }

  List<Widget> _customField(AppLocalizations l10n) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final minutes = sleepMinutesFrom(_minutes.text);
    final range = l10n.sleepInvalid(sleepMin, sleepMax);
    void submit() {
      final typed = sleepMinutesFrom(_minutes.text);
      if (typed != null) _set(SleepMinutes(typed));
    }

    return [
      const SizedBox(height: ShravyaSpace.s),
      PageField(
        controller: _minutes,
        label: l10n.sleepCustomField,
        helper: range,
        helperStyle: text.bodyLarge,
        error: _minutes.text.trim().isEmpty || minutes != null ? null : range,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => submit(),
      ),
      const SizedBox(height: ShravyaSpace.l),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: PlayerColors.accent,
          foregroundColor: PlayerColors.text,
          disabledBackgroundColor: colors.chip,
          disabledForegroundColor: colors.text,
          minimumSize: const Size.fromHeight(ShravyaSize.minTouch),
        ),
        onPressed: minutes == null ? null : submit,
        child: Text(
          minutes == null ? l10n.sleepSet : l10n.sleepSetMinutes(minutes),
        ),
      ),
    ];
  }
}

class _SleepRow extends StatelessWidget {
  const _SleepRow(
    this.text, {
    required this.onTap,
    this.label,
    this.icon,
    this.selected = false,
  });

  final String text;

  /// For the screen reader, when not [text] (a countdown is not read out).
  final String? label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selected,
    label: label ?? text,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: selected ? PlayerColors.raised : Colors.transparent,
      borderRadius: BorderRadius.circular(ShravyaRadii.small),
      child: InkWell(
        borderRadius: BorderRadius.circular(ShravyaRadii.small),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ShravyaSize.minTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ShravyaSpace.m,
              vertical: ShravyaSpace.s,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.bodyLarge!
                        .copyWith(color: PlayerColors.text),
                  ),
                ),
                if (selected || icon != null)
                  Icon(icon ?? Icons.check, color: PlayerColors.text),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
