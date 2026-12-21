import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remedia/main.dart' as app;

void main() {
  for (final status in <bool?>[true, false, null]) {
    testWidgets('Browse YouTube with last sign-in status $status', (
      tester,
    ) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        app.bridge,
        (call) async => call.method == 'youtubeSignedIn' ? status : null,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(app.bridge, null));
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      app.main();
      await tester.pumpAndSettle();
      expect(
        find.text('Browse YouTube'),
        status == false ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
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
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    app.main();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Preferences'));
    await tester.pumpAndSettle();
    expect(find.text('Embedded player'), findsOneWidget);
    expect(find.text('In-app browser'), findsOneWidget);
    bool enabled(String name) => tester
        .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, name))
        .value;
    expect(enabled('TikTok'), isTrue);
    expect(enabled('Instagram'), isFalse);
    await tester.tap(find.text('TikTok'));
    await tester.pumpAndSettle();
    expect(saved, {'TikTok': true, 'Instagram': true});
    expect(find.text('In-app browser'), findsNWidgets(2));
    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(saved, {'TikTok': true, 'Instagram': false});
    expect(enabled('TikTok'), isFalse);
    expect(enabled('Instagram'), isTrue);
  });
}
