// The app's copy of the policy is docs/privacy-policy.md (ST-25 plan 3.1).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Line endings made the same, so Windows and Linux checkouts agree.
String normal(String s) => s.replaceAll('\r\n', '\n');

void main() {
  test('the app ships docs/privacy-policy.md unchanged', () {
    final source = normal(File('../docs/privacy-policy.md').readAsStringSync());
    final copy = normal(File('assets/privacy_policy.md').readAsStringSync());
    expect(
      copy == source,
      isTrue,
      reason:
          'app/assets/privacy_policy.md differs from docs/privacy-policy.md. '
          'Copy it again: cp docs/privacy-policy.md app/assets/privacy_policy.md',
    );
  });

  test('the comparison would catch a change', () {
    expect(normal('a\r\nb') == normal('a\nb'), isTrue);
    expect(normal('a\nb') == normal('a\nc'), isFalse);
  });
}
