import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remedia/link_settings.dart';

void main() {
  const channel = MethodChannel('remedia');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  Map<String, bool>? hosts;
  bool opened = false;

  setUp(() {
    hosts = null;
    opened = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'linkHosts') return hosts;
      if (call.method == 'settings') opened = true;
      return false;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LinkSettings(channel: channel)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Separate Music from YouTube and refresh when returning from Android',
    (tester) async {
      hosts = {
        'youtu.be': true,
        'music.youtube.com': false,
        'www.youtube.com': true,
      };
      await show(tester);
      expect(find.text('2 of 4 addresses enabled'), findsOneWidget);
      expect(find.text('0 of 1 addresses enabled'), findsOneWidget);
      await tester.tap(find.text('YouTube'));
      await tester.pumpAndSettle();
      expect(find.text('youtu.be'), findsOneWidget);
      hosts!['music.youtube.com'] = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 addresses enabled'), findsOneWidget);
      expect(opened, isFalse);
    },
  );

  testWidgets('Manual setup still works without domain status', (tester) async {
    await show(tester);
    expect(find.textContaining('Check your link preferences'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    expect(find.textContaining('Go to Settings'), findsOneWidget);
  });
}
