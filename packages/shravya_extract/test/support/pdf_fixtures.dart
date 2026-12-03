import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
// PdfFormXObject is not exported; used only to put an image inside a form.
// ignore: implementation_imports
import 'package:pdf/src/pdf/obj/formxobject.dart';
import 'package:pdf/widgets.dart' as pw;

/// Builds small PDFs for tests, written to [dir].
class PdfFixtures {
  PdfFixtures(this.dir);
  final Directory dir;

  Future<String> _save(String name, List<int> bytes) async {
    final path = '${dir.path}/$name';
    await File(path).writeAsBytes(bytes);
    return path;
  }

  /// One page: a 24 pt bold heading and a 12 pt paragraph. No page labels.
  Future<String> headingAndBody() async {
    final doc = pw.Document(title: 'Shravya fixture title');
    doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Heading',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text('Body text', style: const pw.TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
    return _save('heading-and-body.pdf', await doc.save());
  }

  /// Five pages labelled: (none), i, ii, 1, 2.
  Future<String> labelled() async {
    final doc = pw.Document();
    for (var i = 1; i <= 5; i++) {
      doc.addPage(pw.Page(build: (_) => pw.Text('Content of page $i')));
    }
    doc.document.pageLabels.labels
      ..[0] = PdfPageLabel(null)
      ..[1] = PdfPageLabel.romanLower()
      ..[3] = PdfPageLabel.arabic();
    return _save('labelled.pdf', await doc.save());
  }

  /// One page with /Rotate 90 and a horizontal line of text in page space.
  Future<String> rotated90() async {
    final doc = PdfDocument();
    final page = PdfPage(
      doc,
      pageFormat: PdfPageFormat.a4,
      rotate: PdfPageRotation.rotate90,
    );
    final font = PdfFont.helvetica(doc);
    page.getGraphics()
      ..setFillColor(PdfColors.black)
      ..drawString(font, 14, 'Rotated line', 72, 600);
    return _save('rotated-90.pdf', await doc.save());
  }

  /// One page mixing text a reader sees with text they don't.
  ///
  /// - "Visible": normal black text.
  /// - "Hidden": render mode invisible.
  /// - "Ghost": white text on the white page.
  /// - "Inverse": white text on a black box (visible).
  /// - "Outside": drawn left of the page edge.
  /// - "Bold": drawn twice at the same spot (fake bold).
  ///
  /// "Hidden" is drawn last: package:pdf sets the invisible render mode and
  /// does not switch it back, so anything drawn after it would be invisible
  /// in a viewer too.
  Future<String> visibility() async {
    final doc = PdfDocument();
    final page = PdfPage(doc, pageFormat: PdfPageFormat.a4);
    final font = PdfFont.helvetica(doc);
    page.getGraphics()
      ..setFillColor(PdfColors.black)
      ..drawString(font, 14, 'Visible', 72, 750)
      ..setFillColor(PdfColors.white)
      ..drawString(font, 14, 'Ghost', 72, 690)
      ..setFillColor(PdfColors.black)
      ..drawRect(60, 650, 200, 30)
      ..fillPath()
      ..setFillColor(PdfColors.white)
      ..drawString(font, 14, 'Inverse', 72, 660)
      ..setFillColor(PdfColors.black)
      ..drawString(font, 14, 'Outside', -400, 600)
      ..drawString(font, 14, 'Bold', 72, 560)
      ..drawString(font, 14, 'Bold', 72, 560)
      ..drawString(
        font,
        14,
        'Hidden',
        72,
        720,
        mode: PdfTextRenderingMode.invisible,
      );
    return _save('visibility.pdf', await doc.save());
  }

  /// [pages] pages, each saying "This is page n."
  Future<String> numberedPages(int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(pw.Page(build: (_) => pw.Text('This is page $i.')));
    }
    return _save('numbered-$pages.pdf', await doc.save());
  }

  /// A small grey image, as raw RGBA, standing in for a scanned page.
  static pw.Widget _picture() => pw.Image(
    pw.RawImage(
      bytes: Uint8List.fromList(List.filled(16 * 16 * 4, 128)),
      width: 16,
      height: 16,
    ),
    width: 400,
    height: 500,
  );

  /// Three pages: text, an image only, text.
  Future<String> imageOnlyMiddle() async {
    final doc = pw.Document();
    doc
      ..addPage(pw.Page(build: (_) => pw.Text('Text before the figure.')))
      ..addPage(pw.Page(build: (_) => pw.Center(child: _picture())))
      ..addPage(pw.Page(build: (_) => pw.Text('Text after the figure.')));
    return _save('image-only-middle.pdf', await doc.save());
  }

  /// [pages] pages that are only images, like a scanned document.
  Future<String> scanned(int pages) async {
    final doc = pw.Document();
    for (var i = 0; i < pages; i++) {
      doc.addPage(pw.Page(build: (_) => pw.Center(child: _picture())));
    }
    return _save('scanned-$pages.pdf', await doc.save());
  }

  /// ST-07 D3: six pages for the picture check.
  ///
  /// 1. text; 2. blank; 3. a drawing of 30 lines (pictures);
  /// 4. a border and one rule, 2 paths (blank); 5. an image inside a form
  /// object (pictures); 6. text.
  Future<String> pictureKinds() async {
    final doc = PdfDocument();
    final font = PdfFont.helvetica(doc);
    PdfGraphics newPage() =>
        PdfPage(doc, pageFormat: PdfPageFormat.a4).getGraphics();
    newPage()
      ..setFillColor(PdfColors.black)
      ..drawString(font, 14, 'Text on the first page.', 72, 700);
    PdfPage(doc, pageFormat: PdfPageFormat.a4);
    final drawing = newPage();
    for (var i = 0; i < 30; i++) {
      drawing
        ..drawLine(72, 100 + i * 20.0, 500, 110 + i * 20.0)
        ..strokePath();
    }
    newPage()
      ..drawRect(36, 36, 520, 770)
      ..strokePath()
      ..drawLine(72, 400, 500, 400)
      ..strokePath();
    final img = PdfImage(
      doc,
      image: Uint8List.fromList(List.filled(16 * 16 * 4, 128)),
      width: 16,
      height: 16,
    );
    final form = PdfFormXObject(doc);
    form.xobjects[img.name] = img;
    form.buf.putString('q 1000 0 0 1000 0 0 cm ${img.name} Do Q\n');
    final formPage = PdfPage(doc, pageFormat: PdfPageFormat.a4);
    formPage.getGraphics().drawXObject(form, 72, 100, w: 400, h: 500);
    // package:pdf 3.13.1 writes the page's resource key without its slash.
    formPage.xObjects['/${form.name}'] = formPage.xObjects.remove(form.name)!;
    newPage()
      ..setFillColor(PdfColors.black)
      ..drawString(font, 14, 'Text on the last page.', 72, 700);
    return _save('picture-kinds.pdf', await doc.save());
  }

  /// [pages] empty pages: nothing drawn at all (ST-07 spec 6).
  Future<String> blank(int pages) async {
    final doc = PdfDocument();
    for (var i = 0; i < pages; i++) {
      PdfPage(doc, pageFormat: PdfPageFormat.a4);
    }
    return _save('blank-$pages.pdf', await doc.save());
  }

  /// [pages] scanned pages, each with a printed page number at the bottom.
  Future<String> scannedWithNumbers(int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(
        pw.Page(
          build: (_) => pw.Column(
            children: [
              pw.Expanded(child: pw.Center(child: _picture())),
              pw.Text('$i', style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
      );
    }
    return _save('scanned-numbers-$pages.pdf', await doc.save());
  }

  /// A paragraph whose first half ends page 1 and second half starts page 2.
  Future<String> paragraphAcrossPages() async {
    final doc = pw.Document();
    doc
      ..addPage(
        pw.Page(
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Introduction to the reader.'),
              pw.Text('The app turns documents into audio so that people'),
            ],
          ),
        ),
      )
      ..addPage(
        pw.Page(
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('can listen while they walk.'),
              pw.SizedBox(height: 30),
              pw.Text('A new paragraph starts here.'),
            ],
          ),
        ),
      );
    return _save('paragraph-across-pages.pdf', await doc.save());
  }

  /// A body paragraph long enough to set the body style.
  static pw.Widget _bodyText(String s) => pw.Text(
    '$s ${'This sentence is ordinary body text for the fixture. ' * 6}',
    style: const pw.TextStyle(fontSize: 11),
  );

  static pw.Widget _heading(String title, {int? outlineLevel}) {
    final text = pw.Text(
      title,
      style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
    );
    return outlineLevel == null
        ? text
        : pw.Outline(
            name: title,
            title: title,
            level: outlineLevel,
            child: text,
          );
  }

  /// ST-05: five pages with an outline. Page 1 is a cover (not in the
  /// outline); "1 Introduction" (depth 1) and "1.1 Scope" (depth 2) on page
  /// 2; "1.1.1 Detail" (depth 3) on page 3, with "Too deep" (depth 4) under
  /// it; "2 Methods" (depth 1) on page 4.
  Future<String> withOutline() async {
    final doc = pw.Document();
    void add(List<pw.Widget> children) => doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
    add([_bodyText('Cover page.')]);
    add([
      _heading('1 Introduction', outlineLevel: 0),
      _bodyText('Intro.'),
      _heading('1.1 Scope', outlineLevel: 1),
      _bodyText('Scope.'),
    ]);
    add([
      _heading('1.1.1 Detail', outlineLevel: 2),
      _bodyText('Detail.'),
      _heading('Too deep', outlineLevel: 3),
      _bodyText('Deep.'),
    ]);
    add([_heading('2 Methods', outlineLevel: 0), _bodyText('Methods.')]);
    add([_bodyText('More methods.')]);
    return _save('with-outline.pdf', await doc.save());
  }

  /// ST-05: [pages] pages without an outline, each with a running header
  /// and a page number; a bold 18-point heading "Part n" every 5 pages.
  Future<String> headingsNoOutline(int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(
        pw.Page(
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'A Study of Things',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 40),
              if (i % 5 == 1) _heading('Part ${(i ~/ 5) + 1} Findings'),
              _bodyText('Page $i text.'),
              pw.Spacer(),
              pw.Center(
                child: pw.Text('$i', style: const pw.TextStyle(fontSize: 8)),
              ),
            ],
          ),
        ),
      );
    }
    return _save('headings-$pages.pdf', await doc.save());
  }

  /// ST-05: an outline with a single entry (not usable), and real headings.
  Future<String> oneEntryOutline() async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _heading('Cover', outlineLevel: 0),
            _bodyText('First.'),
            _heading('Background'),
            _bodyText('Second.'),
          ],
        ),
      ),
    );
    return _save('one-entry-outline.pdf', await doc.save());
  }

  /// ST-06: [pages] pages, each with the running header "Shravya Test
  /// Report" at the top and "Page n of [pages]" at the bottom, and body text.
  /// Page 1's body has a word split inside it ("docu-" / "ment"); the body
  /// of page 2 ends with "the agree-" and page 3's starts with "ment was
  /// signed.", a word split over a page break.
  Future<String> runningHeaderFooter(int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(
        pw.Page(
          margin: const pw.EdgeInsets.all(24),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Shravya Test Report',
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 60),
              if (i == 1)
                pw.Text('This is a long docu-\nment about many things.'),
              if (i == 3) pw.Text('ment was signed by everyone.'),
              _bodyText('Page $i text.'),
              if (i == 2) pw.Text('In the end we wrote the agree-'),
              pw.Spacer(),
              pw.Center(
                child: pw.Text(
                  'Page $i of $pages',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return _save('running-$pages.pdf', await doc.save());
  }

  /// ST-06 F1: [pages] slide-like pages without an outline. A bold 16-point
  /// footer "Glenn Research Center" sits at about 89% of the page height
  /// (inside the 12% cleanup band, outside detection's 8% band), and a bold
  /// heading "Part n Findings" starts every 5 pages.
  Future<String> boldFooter(int pages) async {
    final doc = pw.Document();
    for (var i = 1; i <= pages; i++) {
      doc.addPage(
        pw.Page(
          margin: const pw.EdgeInsets.all(24),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(height: 60),
              if (i % 5 == 1) _heading('Part ${(i ~/ 5) + 1} Findings'),
              _bodyText('Slide $i text.'),
              pw.Spacer(),
              pw.Text(
                'Glenn Research Center',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 50),
            ],
          ),
        ),
      );
    }
    return _save('bold-footer-$pages.pdf', await doc.save());
  }

  Future<String> notAPdf() =>
      _save('not-a-pdf.pdf', 'hello, not a pdf'.codeUnits);

  /// The first 200 bytes of a real PDF: the header survives, nothing else.
  Future<String> truncated() async {
    final full = await File(await numberedPages(3)).readAsBytes();
    return _save('truncated.pdf', full.sublist(0, 200));
  }
}
