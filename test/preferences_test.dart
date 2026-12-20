import 'package:flutter_test/flutter_test.dart';
import 'package:remedia/main.dart' as app;

void main() {
  testWidgets('Playback modes are independent and restored on startup', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    var saved = {'TikTok': false, 'Instagram': true};
    messenger.setMockMethodCallHandler(app.bridge, (call) async {
      switch (call.method) {
        case 'websites':
          return saved;
        case 'setWebsites':
          saved = Map<String, bool>.from(call.arguments as Map);
        case 'muted':
          return true;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(app.bridge, null));
    app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Preferences'));
    await tester.pumpAndSettle();
    expect(find.text('Embedded player'), findsOneWidget);
    expect(find.text('Website in ReMedia'), findsOneWidget);
    await tester.tap(find.text('TikTok'));
    await tester.pumpAndSettle();
    expect(saved, {'TikTok': true, 'Instagram': true});
    expect(find.text('Website in ReMedia'), findsNWidgets(2));
    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(saved, {'TikTok': true, 'Instagram': false});
  });
}
