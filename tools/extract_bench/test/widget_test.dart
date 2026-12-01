import 'package:extract_bench/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the run button', (tester) async {
    await tester.pumpWidget(const BenchApp());
    expect(find.text('Run'), findsOneWidget);
  });
}
