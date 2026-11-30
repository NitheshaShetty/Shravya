import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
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

  Future<String> notAPdf() =>
      _save('not-a-pdf.pdf', 'hello, not a pdf'.codeUnits);

  /// The first 200 bytes of a real PDF: the header survives, nothing else.
  Future<String> truncated() async {
    final full = await File(await numberedPages(3)).readAsBytes();
    return _save('truncated.pdf', full.sublist(0, 200));
  }
}
