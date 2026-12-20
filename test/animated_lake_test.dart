import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remedia/animated_lake.dart';

void main() {
  testWidgets('The lake loops and stops when reduced motion is enabled', (
    tester,
  ) async {
    Widget scene(bool reduced) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: const Center(child: SizedBox(width: 300, child: AnimatedLake())),
    );
    await tester.pumpWidget(scene(false));
    expect(tester.getSize(find.byType(CustomPaint).last), const Size(300, 195));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isTrue);
    }
    await tester.pumpWidget(scene(true));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(scene(false));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
