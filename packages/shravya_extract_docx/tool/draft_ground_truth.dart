// Drafts ground truth for DOCX corpus files that have none yet (ST-03 task
// F4). Run from packages/shravya_extract_docx:
//   dart run tool/draft_ground_truth.dart
//
// Independent of the extractor on purpose: a small DOM reader over the raw
// XML. For each file it picks 3 sample passages (2 to 3 top-level
// paragraphs, at about 20%, 50% and 80% through), with their page in Word's
// layout where the file has one. Drafts go to
// corpus/docx/ground-truth/drafts/ and must be checked by hand against the
// LibreOffice rendering (the docx-render CI artifact) before they move up to
// corpus/docx/ground-truth/.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:xml/xml.dart';

const _corpus = '../../corpus/docx';

void main() {
  final drafts = Directory('$_corpus/ground-truth/drafts')
    ..createSync(recursive: true);
  for (final f in Directory(_corpus).listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    if (!name.endsWith('.docx')) continue;
    final base = name.substring(0, name.length - 5);
    if (File('$_corpus/ground-truth/$base.json').existsSync()) continue;
    final draft = _draft(f, name);
    File('${drafts.path}/$base.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(draft));
    stdout.writeln('Drafted $base.json');
  }
}

Map<String, Object?> _draft(File f, String name) {
  final zip = ZipDecoder().decodeBytes(f.readAsBytesSync());
  String? part(String p) {
    final e = zip.findFile(p);
    return e == null ? null : utf8.decode(e.content, allowMalformed: true);
  }

  final doc = XmlDocument.parse(part('word/document.xml')!);
  final app = part('docProps/app.xml') ?? '';
  final wordPages = int.tryParse(
    RegExp(r'<Pages>(\d+)</Pages>').firstMatch(app)?.group(1) ?? '',
  );
  final marks = doc.findAllElements('w:lastRenderedPageBreak').length;
  final hasLayout = marks > 0;

  // (page, text) for every top-level paragraph, in order.
  final paras = <(int, String)>[];
  var page = 1;
  var pendingExplicit = false;
  final body = doc.rootElement.getElement('w:body')!;
  for (final el in body.childElements) {
    if (el.name.qualified == 'w:p') {
      final startsPage = _marksAtStart(el) || _pageBreakBefore(el);
      if (hasLayout && startsPage && !pendingExplicit && paras.isNotEmpty) {
        page++;
      }
      if (!hasLayout && pendingExplicit) page++;
      pendingExplicit = false;
      final text = _text(el);
      if (text.isNotEmpty) paras.add((page, text));
      // Breaks after text in this paragraph.
      final inside = _breaksAfterText(el);
      if (inside > 0) {
        page += inside - (_endsWithExplicitBreak(el) ? 1 : 0);
        if (_endsWithExplicitBreak(el)) pendingExplicit = true;
      }
    } else if (el.name.qualified == 'w:tbl') {
      for (final tr in el.findElements('w:tr')) {
        var most = 0;
        for (final tc in tr.findElements('w:tc')) {
          final n =
              tc.findAllElements('w:lastRenderedPageBreak').length +
              tc
                  .findAllElements('w:br')
                  .where((b) => b.getAttribute('w:type') == 'page')
                  .length;
          if (n > most) most = n;
        }
        if (most > 0 && !pendingExplicit) page += most;
        pendingExplicit = false;
      }
    }
  }

  final picks = <Map<String, Object?>>[];
  for (final at in [0.2, 0.5, 0.8]) {
    final want = (page * at).ceil().clamp(1, page);
    for (var p = want; p <= page; p++) {
      final onPage = [
        for (final x in paras)
          if (x.$1 == p && x.$2.length >= 40) x.$2,
      ];
      if (onPage.length >= 2 && !picks.any((x) => x['page'] == p)) {
        picks.add({
          'page': hasLayout ? p : null,
          'pageSource': hasLayout ? 'word' : 'libreoffice (fill in)',
          'paragraphs': onPage.take(3).toList(),
        });
        break;
      }
    }
  }
  return {
    'file': name,
    'category': '-',
    'script': 'latin',
    'wordPages': wordPages,
    'checkedBy': null,
    'pages': picks,
  };
}

/// Text of a paragraph: w:t outside deleted text, fallbacks, text boxes and
/// hidden runs, whitespace collapsed.
String _text(XmlElement p) {
  final b = StringBuffer();
  void walk(XmlElement e) {
    final n = e.name.qualified;
    if (n == 'w:del' || n == 'mc:Fallback' || n == 'w:txbxContent') return;
    if (n == 'w:r' && e.getElement('w:rPr')?.getElement('w:vanish') != null) {
      return;
    }
    if (n == 'w:t') b.write(e.innerText);
    if (n == 'w:tab' || n == 'w:br') b.write(' ');
    for (final c in e.childElements) {
      walk(c);
    }
  }

  walk(p);
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _pageBreakBefore(XmlElement p) =>
    p.getElement('w:pPr')?.getElement('w:pageBreakBefore') != null;

/// A rendered mark or page break before any text in the paragraph.
bool _marksAtStart(XmlElement p) {
  for (final e in p.descendantElements) {
    final n = e.name.qualified;
    if (n == 'w:t' && e.innerText.trim().isNotEmpty) return false;
    if (n == 'w:lastRenderedPageBreak') return true;
    if (n == 'w:br' && e.getAttribute('w:type') == 'page') return true;
  }
  return false;
}

/// Page breaks or rendered marks that come after some text.
int _breaksAfterText(XmlElement p) {
  var seenText = false;
  var n = 0;
  for (final e in p.descendantElements) {
    final name = e.name.qualified;
    if (name == 'w:txbxContent') break;
    if (name == 'w:t' && e.innerText.trim().isNotEmpty) seenText = true;
    final isBreak =
        name == 'w:lastRenderedPageBreak' ||
        (name == 'w:br' && e.getAttribute('w:type') == 'page');
    if (isBreak && seenText) n++;
  }
  return n;
}

bool _endsWithExplicitBreak(XmlElement p) {
  XmlElement? last;
  for (final e in p.descendantElements) {
    final n = e.name.qualified;
    if (n == 'w:t' && e.innerText.trim().isNotEmpty) last = null;
    if (n == 'w:br' && e.getAttribute('w:type') == 'page') last = e;
  }
  return last != null;
}
