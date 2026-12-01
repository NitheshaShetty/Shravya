// Drafts ground truth for DOCX corpus files that have none yet (ST-03 task
// F4, spec 6). Run from packages/shravya_extract_docx:
//   dart run tool/draft_ground_truth.dart
//
// Independent of the extractor on purpose: a small DOM reader over the raw
// XML, using only top-level paragraphs. For each file it picks 3 sample
// passages (2 to 3 paragraphs on one page, at about 20%, 50% and 80%
// through the document).
//
// Expected pages (spec 6): only from Word's own record, and only where it is
// unambiguous. Page boundaries are Word's marks, explicit page breaks and
// new-page sections between top-level paragraphs (a break and a mark at the
// same place count once). A table holding marks or breaks, and a table of
// contents (Word records no marks there), are unknown stretches. A passage
// gets a page only when no unknown stretch lies between it and the start
// (counted forward) or the end (counted back from Word's saved page count).
//
// Drafts go to corpus/docx/ground-truth/drafts/. Their text is checked
// against the LibreOffice rendering (docx-render CI artifact) before they
// move to corpus/docx/ground-truth/.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:xml/xml.dart';

const _corpus = '../../corpus/docx';

void main(List<String> args) {
  final redo = args.contains('--all');
  final drafts = Directory('$_corpus/ground-truth/drafts')
    ..createSync(recursive: true);
  for (final f in Directory(_corpus).listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    if (!name.endsWith('.docx')) continue;
    final base = name.substring(0, name.length - 5);
    if (!redo && File('$_corpus/ground-truth/$base.json').existsSync()) {
      continue;
    }
    final draft = _draft(f, name);
    File('${drafts.path}/$base.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(draft));
    final pages = (draft['pages'] as List).map((p) => (p as Map)['page']);
    stdout.writeln('Drafted $base.json: pages $pages');
  }
}

/// One step through the body: a page boundary, an unknown stretch, or a
/// usable paragraph.
sealed class _Ev {}

class _Boundary extends _Ev {}

class _Unknown extends _Ev {}

class _Para extends _Ev {
  _Para(this.text);
  final String text;
}

Map<String, Object?> _draft(File f, String name) {
  final zip = ZipDecoder().decodeBytes(f.readAsBytesSync());
  String? part(String p) {
    final e = zip.findFile(p);
    return e == null ? null : utf8.decode(e.content, allowMalformed: true);
  }

  final doc = XmlDocument.parse(part('word/document.xml')!);
  final app = part('docProps/app.xml') ?? '';
  int? appNum(String tag) => int.tryParse(
    RegExp('<$tag>(\\d+)</$tag>').firstMatch(app)?.group(1) ?? '',
  );
  final wordPages = appNum('Pages');
  final words = appNum('Words');
  final marks = doc.findAllElements('w:lastRenderedPageBreak').length;
  final explicit =
      doc
          .findAllElements('w:br')
          .where((b) => b.getAttribute('w:type') == 'page')
          .length +
      doc.findAllElements('w:pageBreakBefore').length;
  // The same plausibility rule as spec 6 / the extractor's auto mode.
  final layout =
      marks > 0 &&
      wordPages != null &&
      (words == null || words / wordPages <= 1000) &&
      (wordPages <= 1 || marks + explicit >= 0.5 * (wordPages - 1));

  final body = doc.rootElement.getElement('w:body')!;
  final sectTypes = [
    for (final s in body.findAllElements('w:sectPr'))
      if (s.parentElement?.name.qualified != 'w:sectPrChange')
        s.getElement('w:type')?.getAttribute('w:val') ?? 'nextPage',
  ];
  var section = 0;

  final evs = <_Ev>[];
  final tocEntries = <(String, int)>[];
  final bodyParas = <String>[];
  var boundaryPending = false; // a boundary with no text after it yet
  void boundary() {
    if (!boundaryPending) evs.add(_Boundary());
    boundaryPending = true;
  }

  var tocDepth = 0; // open fields that are a table of contents
  final fieldIsToc = <bool>[];
  var pendingInstr = false;

  // Top-level blocks, stepping into content controls (Word wraps a table of
  // contents in one) and custom XML.
  Iterable<XmlElement> blocks(XmlElement parent) sync* {
    for (final c in parent.childElements) {
      final q = c.name.qualified;
      if (q == 'w:sdt') {
        final content = c.getElement('w:sdtContent');
        if (content != null) yield* blocks(content);
      } else if (q == 'w:customXml') {
        yield* blocks(c);
      } else {
        yield c;
      }
    }
  }

  for (final el in blocks(body)) {
    final n = el.name.qualified;
    if (n == 'w:tbl') {
      // A table is plain when every mark in it starts a row (no text before
      // it in the row): each is one page boundary. Marks inside rows, or
      // explicit breaks, make it an unknown stretch.
      var plain = true;
      final rowStarts = <bool>[];
      for (final tr in el.findAllElements('w:tr')) {
        var rowText = false;
        var start = false;
        for (final e in tr.descendantElements) {
          final q = e.name.qualified;
          if (q == 'w:t' && e.innerText.trim().isNotEmpty) rowText = true;
          if (q == 'w:br' && e.getAttribute('w:type') == 'page') plain = false;
          if (q == 'w:lastRenderedPageBreak') {
            if (rowText) {
              plain = false;
            } else {
              start = true;
            }
          }
        }
        rowStarts.add(start);
        if (tr.ancestorElements
                .where((a) => a.name.qualified == 'w:tbl')
                .length >
            1) {
          // A nested table's rows: not counted separately.
          rowStarts.removeLast();
        }
      }
      if (!plain) {
        evs.add(_Unknown());
        boundaryPending = false;
        continue;
      }
      for (final st in rowStarts) {
        if (st) boundary();
        // The row's text is content on the page.
        boundaryPending = false;
      }
      continue;
    }
    if (n != 'w:p') continue;

    if (el.getElement('w:pPr')?.getElement('w:pageBreakBefore') != null) {
      boundary();
    }
    final text = StringBuffer();
    var split = false;
    var inToc = tocDepth > 0;
    void walk(XmlElement e) {
      final q = e.name.qualified;
      if (q == 'w:del' || q == 'mc:Fallback') return;
      // Text boxes and pictures are content on the page (so a mark after
      // them is a new page), but not sample text.
      if (q == 'w:txbxContent') {
        if (e.innerText.trim().isNotEmpty) boundaryPending = false;
        return;
      }
      if (q == 'w:drawing' || q == 'w:pict') boundaryPending = false;
      if (q == 'w:r' && e.getElement('w:rPr')?.getElement('w:vanish') != null) {
        return;
      }
      if (q == 'w:fldChar') {
        switch (e.getAttribute('w:fldCharType')) {
          case 'begin':
            fieldIsToc.add(false);
            pendingInstr = true;
          case 'end':
            if (fieldIsToc.isNotEmpty && fieldIsToc.removeLast()) tocDepth--;
        }
      }
      if (q == 'w:instrText' && pendingInstr && fieldIsToc.isNotEmpty) {
        if (e.innerText.trim().toUpperCase().startsWith('TOC')) {
          fieldIsToc[fieldIsToc.length - 1] = true;
          tocDepth++;
          inToc = true;
        }
        pendingInstr = false;
      }
      final isMark = q == 'w:lastRenderedPageBreak';
      final isBreak = q == 'w:br' && e.getAttribute('w:type') == 'page';
      if (isMark || isBreak) {
        if (text.toString().trim().isEmpty) {
          boundary();
        } else {
          split = true;
          boundary();
        }
      }
      if (q == 'w:t' && e.innerText.trim().isNotEmpty) {
        text.write(e.innerText);
        boundaryPending = false;
      }
      if (q == 'w:tab' || (q == 'w:br' && !isBreak)) text.write(' ');
      for (final c in e.childElements) {
        walk(c);
      }
    }

    walk(el);
    final t = text.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (inToc || tocDepth > 0) {
      final m = RegExp(r'^(.*\S)\s+(\d+)$').firstMatch(t);
      if (m != null) tocEntries.add((m.group(1)!, int.parse(m.group(2)!)));
      if (evs.isEmpty || evs.last is! _Unknown) evs.add(_Unknown());
      boundaryPending = false;
    } else if (t.isNotEmpty && !split) {
      evs.add(_Para(t));
      bodyParas.add(t);
    } else if (t.isNotEmpty) {
      // Split by a break: its parts are on two pages; not used as a sample.
      evs.add(_Para(''));
    }
    // A section ending here: the next one starts a page unless continuous.
    if (el.getElement('w:pPr')?.getElement('w:sectPr') != null) {
      section++;
      final next = section < sectTypes.length ? sectTypes[section] : 'nextPage';
      if (next != 'continuous' && next != 'nextColumn') boundary();
    }
  }

  if (Platform.environment['DRAFT_DEBUG'] == name) {
    var pg = 1;
    for (final e in evs) {
      switch (e) {
        case _Boundary():
          pg++;
          stdout.writeln('---- page $pg');
        case _Unknown():
          stdout.writeln('???? unknown stretch');
        case _Para():
          stdout.writeln(
            '  ${e.text.length > 60 ? e.text.substring(0, 60) : e.text}',
          );
      }
    }
  }

  // Pages, forward from the start and back from Word's saved count.
  final forward = List<int?>.filled(evs.length, null);
  final backward = List<int?>.filled(evs.length, null);
  var page = 1;
  var known = true;
  for (var i = 0; i < evs.length; i++) {
    final e = evs[i];
    if (e is _Unknown) known = false;
    if (e is _Boundary) page++;
    if (e is _Para && known) forward[i] = page;
  }
  if (layout) {
    var after = 0;
    known = true;
    for (var i = evs.length - 1; i >= 0; i--) {
      final e = evs[i];
      if (e is _Unknown) known = false;
      if (e is _Para && known) backward[i] = wordPages - after;
      if (e is _Boundary) after++;
    }
  }

  // Expected pages from the document's own contents, where usable: Word
  // printed these numbers. Plausible when they never decrease, stay within
  // Word's page count, and numbering restarts at most in the first section
  // (an offset, such as a title page numbered 0).
  final starts = [
    for (final m in RegExp(
      r'<w:pgNumType[^>]*w:start="(\d+)"',
    ).allMatches(doc.toXmlString()))
      int.parse(m.group(1)!),
  ];
  final offset = starts.length == 1 ? 1 - starts.single : 0;
  final nums = [for (final e in tocEntries) e.$2 + offset];
  var tocOk =
      layout &&
      tocEntries.length >= 6 &&
      starts.length <= 1 &&
      nums.every((n) => n >= 1 && n <= wordPages);
  for (var i = 1; tocOk && i < nums.length; i++) {
    if (nums[i] < nums[i - 1]) tocOk = false;
  }
  if (tocOk) {
    final picks = <Map<String, Object?>>[];
    for (final at in [0.2, 0.5, 0.8]) {
      for (
        var k = (tocEntries.length * at).floor();
        k < tocEntries.length;
        k++
      ) {
        final (heading, _) = tocEntries[k];
        final i = bodyParas.indexOf(heading);
        if (i < 0 || i + 1 >= bodyParas.length) continue;
        final next = bodyParas[i + 1];
        if (next.length < 40) continue;
        picks.add({
          'page': nums[k],
          'pageFrom': 'contents',
          // The heading, and the start of the paragraph after it (kept
          // with the heading on its page).
          'paragraphs': [
            heading,
            next.length > 120 ? next.substring(0, 120) : next,
          ],
        });
        break;
      }
    }
    return {
      'file': name,
      'category': '-',
      'script': 'latin',
      'wordPages': wordPages,
      'wordLayout': layout,
      'checkedBy': null,
      'pages': picks,
    };
  }

  // Candidate passages: runs of paragraphs (40+ chars) with no boundary.
  final picks = <Map<String, Object?>>[];
  final paraIdx = [
    for (var i = 0; i < evs.length; i++)
      if (evs[i] is _Para && (evs[i] as _Para).text.length >= 40) i,
  ];
  for (final at in [0.2, 0.5, 0.8]) {
    if (paraIdx.isEmpty) break;
    final start = (paraIdx.length * at).floor().clamp(0, paraIdx.length - 1);
    for (var k = start; k < paraIdx.length; k++) {
      final i = paraIdx[k];
      final group = <String>[(evs[i] as _Para).text];
      for (var j = i + 1; j < evs.length && group.length < 3; j++) {
        final e = evs[j];
        if (e is! _Para) break;
        if (e.text.length >= 40) group.add(e.text);
      }
      if (group.length < 2) continue;
      if (picks.any((p) => (p['paragraphs'] as List).first == group.first)) {
        continue;
      }
      final pg = layout ? (forward[i] ?? backward[i]) : null;
      picks.add({
        'page': pg,
        'pageFrom': pg == null
            ? null
            : (forward[i] != null ? 'start' : 'end (Word page count)'),
        'paragraphs': group,
      });
      break;
    }
  }
  return {
    'file': name,
    'category': '-',
    'script': 'latin',
    'wordPages': wordPages,
    'wordLayout': layout,
    'checkedBy': null,
    'pages': picks,
  };
}
