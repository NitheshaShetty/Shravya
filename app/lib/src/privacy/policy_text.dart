// The privacy policy's Markdown, turned into blocks the policy screen draws
// (ST-25 plan 3.2). Only what the policy uses: headings 1 to 3, paragraphs,
// "- " bullets and **bold**. HTML comments (notes for the author) are left
// out.
import 'package:flutter/foundation.dart';

/// A run of text, bold or not.
@immutable
class PolicySpan {
  const PolicySpan(this.text, {this.bold = false});
  final String text;
  final bool bold;

  @override
  bool operator ==(Object other) =>
      other is PolicySpan && other.text == text && other.bold == bold;

  @override
  int get hashCode => Object.hash(text, bold);

  @override
  String toString() => bold ? '**$text**' : text;
}

@immutable
sealed class PolicyBlock {
  const PolicyBlock(this.spans);
  final List<PolicySpan> spans;

  /// The words, without marks.
  String get plain => spans.map((s) => s.text).join();
}

class PolicyHeading extends PolicyBlock {
  const PolicyHeading(this.level, super.spans);
  final int level;
}

class PolicyParagraph extends PolicyBlock {
  const PolicyParagraph(super.spans);
}

class PolicyBullet extends PolicyBlock {
  const PolicyBullet(super.spans);
}

final _comment = RegExp(r'<!--.*?-->', dotAll: true);
final _heading = RegExp(r'^(#{1,3})\s+(.*)$');
final _bold = RegExp(r'\*\*(.+?)\*\*');

/// Splits [text] into plain and bold spans at `**`.
List<PolicySpan> policySpans(String text) {
  final spans = <PolicySpan>[];
  var at = 0;
  for (final m in _bold.allMatches(text)) {
    if (m.start > at) spans.add(PolicySpan(text.substring(at, m.start)));
    spans.add(PolicySpan(m.group(1)!, bold: true));
    at = m.end;
  }
  if (at < text.length) spans.add(PolicySpan(text.substring(at)));
  return spans;
}

List<PolicyBlock> parsePolicy(String markdown) {
  final lines = markdown
      .replaceAll('\r\n', '\n')
      .replaceAll(_comment, '')
      .split('\n');
  final blocks = <PolicyBlock>[];
  final open = <String>[];
  var openIsBullet = false;

  void close() {
    if (open.isEmpty) return;
    final spans = policySpans(open.join(' '));
    blocks.add(openIsBullet ? PolicyBullet(spans) : PolicyParagraph(spans));
    open.clear();
  }

  for (final raw in lines) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      close();
      continue;
    }
    final h = _heading.firstMatch(line);
    if (h != null) {
      close();
      blocks.add(PolicyHeading(h.group(1)!.length, policySpans(h.group(2)!)));
      continue;
    }
    if (line.startsWith('- ')) {
      close();
      openIsBullet = true;
      open.add(line.substring(2).trim());
      continue;
    }
    // An indented line goes on with the bullet above; any other line goes
    // on with the paragraph, or starts one.
    if (open.isNotEmpty && (!openIsBullet || raw.startsWith(' '))) {
      open.add(line.trim());
      continue;
    }
    close();
    openIsBullet = false;
    open.add(line.trim());
  }
  close();
  return blocks;
}

/// The date in the "Effective" bullet, or null.
String? policyEffective(List<PolicyBlock> blocks) {
  for (final b in blocks) {
    if (b is PolicyBullet &&
        b.spans.isNotEmpty &&
        b.spans.first.bold &&
        b.spans.first.text.startsWith('Effective')) {
      final date = b.spans.skip(1).map((s) => s.text).join().trim();
      return date.isEmpty ? null : date;
    }
  }
  return null;
}
