import 'package:shravya_extract/shravya_extract.dart';
import 'package:test/test.dart';

PdfChar ch(
  String s, {
  double x = 10,
  double y = 10,
  int mode = RenderMode.fill,
  int fill = 0xFF000000,
  bool generated = false,
  bool unmapped = false,
  int? code,
}) => PdfChar(
  code: code ?? s.codeUnitAt(0),
  box: Box(x, y, x + 6, y + 10),
  fontSize: 12,
  fontWeight: 400,
  renderMode: mode,
  fill: fill,
  angle: 0,
  generated: generated,
  unmapped: unmapped,
);

PdfPageText pageOf(List<PdfChar> chars, {List<Box> backgrounds = const []}) =>
    PdfPageText(
      index: 0,
      width: 600,
      height: 800,
      rotation: 0,
      chars: chars,
      backgrounds: backgrounds,
    );

String textOf(FilteredChars f) =>
    String.fromCharCodes(f.chars.map((c) => c.code));

void main() {
  test('plain characters are kept', () {
    final f = filterChars(pageOf([ch('a'), ch('b', x: 16)]));
    expect(textOf(f), 'ab');
  });

  test('invisible and clip-only render modes are dropped', () {
    final f = filterChars(
      pageOf([
        ch('a', mode: RenderMode.invisible),
        ch('b', x: 16, mode: RenderMode.clip),
        ch('c', x: 22, mode: RenderMode.stroke),
      ]),
    );
    expect(textOf(f), 'c');
    expect(f.invisible, 2);
  });

  test('fully transparent fill is dropped, but not for stroked text', () {
    final f = filterChars(
      pageOf([
        ch('a', fill: 0x00000000),
        ch('b', x: 16, mode: RenderMode.stroke, fill: 0x00000000),
      ]),
    );
    expect(textOf(f), 'b');
  });

  test('white text is dropped unless it sits on a background', () {
    final f = filterChars(
      pageOf(
        [ch('a', fill: 0xFFFFFFFF), ch('b', x: 100, y: 100, fill: 0xFFFFFFFF)],
        backgrounds: [const Box(90, 90, 200, 130)],
      ),
    );
    expect(textOf(f), 'b');
    expect(f.whiteOnNothing, 1);
  });

  test('characters centred off the page are dropped', () {
    final f = filterChars(pageOf([ch('a', x: -50), ch('b', y: 900), ch('c')]));
    expect(textOf(f), 'c');
    expect(f.offPage, 2);
  });

  test('a character drawn twice in the same place is kept once', () {
    final f = filterChars(pageOf([ch('B'), ch('B', x: 10.3), ch('B', x: 30)]));
    expect(textOf(f), 'BB');
    expect(f.duplicates, 1);
  });

  test('unmapped characters are dropped and counted', () {
    final f = filterChars(
      pageOf([
        ch('a', unmapped: true),
        ch('x', code: 0xFFFD),
        ch('y', code: 0xE010),
        ch('z'),
      ]),
    );
    expect(textOf(f), 'z');
    expect(f.unmapped, 3);
  });

  test('generated spaces are always kept', () {
    final f = filterChars(
      pageOf([ch('a'), ch(' ', x: -100, generated: true), ch('b', x: 20)]),
    );
    expect(textOf(f), 'a b');
  });
}
