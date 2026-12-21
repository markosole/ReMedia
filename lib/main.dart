import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'account_page.dart';
import 'video.dart';
import 'link_settings.dart';
import 'animated_lake.dart';
import 'clip_viewer.dart';

const blue = Color(0xff1479ff),
    light = Color(0xff65a9ff),
    muted = Color(0xffa4b2c9),
    surface = Color(0xff0d121b),
    line = Color(0xff253043);
const bridge = MethodChannel('remedia');

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ReMedia',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xff05070b),
      colorScheme: const ColorScheme.dark(primary: light, surface: surface),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xff0968e5),
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    home: const Home(),
  ),
);

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final field = TextEditingController();
  String? video, error, accountHost;
  String source = '';
  bool fullscreen = false, failed = false;
  int revision = 0;
  bool soundOff = true;
  bool? youtubeSignedIn;
  final websites = {'TikTok': true, 'Instagram': false};
  bool browser = false;
  Map<Object?, Object?>? clip;
  bool get isClip =>
      video != null && !Uri.parse(video!).host.endsWith('youtube.com');

  @override
  void initState() {
    super.initState();
    bridge.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'open':
          Navigator.of(context).popUntil((route) => route.isFirst);
          open(call.arguments);
        case 'youtubeSignedIn':
          setState(() => youtubeSignedIn = call.arguments);
        case 'accountHost':
          setState(() => accountHost = call.arguments);
        case 'fullscreen':
          setState(() => fullscreen = call.arguments);
        case 'profileWebsite':
          if (isClip) setState(() => browser = true);
        case 'clip':
          if (isClip) setState(() => clip = call.arguments);
        case 'sound':
          setState(() => soundOff = call.arguments);
        case 'close':
          setState(() {
            video = null;
            fullscreen = failed = false;
          });
        case 'failed':
          setState(() => failed = true);
      }
    });
    loadPreferences();
  }

  Future<void> loadPreferences() async {
    final signedIn = await bridge.invokeMethod<bool>('youtubeSignedIn');
    if (!mounted) return;
    if (signedIn != null) setState(() => youtubeSignedIn = signedIn);
    final saved = await bridge.invokeMapMethod<String, bool>('websites');
    if (!mounted) return;
    if (saved != null) websites.addAll(saved);
    bridge.invokeMethod<String>('initial').then((link) {
      if (mounted && link != null && revision == 0) open(link);
    });
  }

  @override
  void dispose() {
    bridge.setMethodCallHandler(null);
    field.dispose();
    super.dispose();
  }

  void open(String text) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      revision++;
      clip = null;
      accountHost = null;
      fullscreen = failed = false;
      source = text;
      video = videoUrl(text);
      browser =
          websites[video?.startsWith('https://www.instagram.com/') == true
              ? 'Instagram'
              : 'TikTok']!;
      error = video == null
          ? 'Use a YouTube, Instagram or TikTok video link.'
          : null;
      if (video != null) field.clear();
    });
  }

  Future<void> back({bool navigate = false}) async {
    if (await bridge.invokeMethod<bool>('exitFullscreen') == true || !mounted) {
      return;
    }
    if (navigate &&
        !isClip &&
        accountHost == null &&
        await bridge.invokeMethod<bool>('youtubeBack') == true) {
      return;
    }
    if (!mounted) return;
    setState(() {
      video = null;
      fullscreen = failed = false;
    });
  }

  Future<void> preferences() async {
    var startMuted = await bridge.invokeMethod<bool>('muted') ?? true;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('Preferences'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start muted'),
                subtitle: const Text('Applies to new videos and music tracks.'),
                value: startMuted,
                onChanged: (value) {
                  update(() => startMuted = value);
                  bridge.invokeMethod('setMuted', value);
                },
              ),
              const Divider(color: line, height: 28),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Use embedded player',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              for (final platform in websites.keys)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(platform),
                  subtitle: Text(
                    websites[platform]! ? 'In-app browser' : 'Embedded player',
                  ),
                  value: !websites[platform]!,
                  onChanged: (value) {
                    update(() => websites[platform] = !value);
                    bridge.invokeMethod('setWebsites', websites);
                  },
                ),
              const Text('Turn off to use the in-app browser for new links.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Widget get settingsButton => IconButton(
    tooltip: 'Preferences',
    onPressed: preferences,
    icon: const Icon(Icons.tune_rounded),
  );

  Future<void> defaults() => showDialog<void>(
    context: context,
    builder: (_) => const LinkSettings(channel: bridge),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: video == null,
    onPopInvokedWithResult: (popped, result) {
      if (!popped) back(navigate: true);
    },
    child: Scaffold(
      body: isClip
          ? ClipViewer(
              key: ValueKey(revision),
              url: video!,
              state: clip,
              browser: browser,
              muted: soundOff,
              failed: failed,
              close: back,
              retry: () => open(source),
              channel: bridge,
            )
          : SafeArea(
              child: video == null
                  ? home()
                  : Column(
                      children: [
                        Offstage(
                          offstage: fullscreen,
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Close video',
                                onPressed: back,
                                icon: const Icon(Icons.arrow_back),
                              ),
                              Expanded(
                                child: Text(
                                  accountHost ?? 'ReMedia',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (accountHost == null) ...[
                                IconButton(
                                  tooltip: 'YouTube history',
                                  onPressed: () =>
                                      bridge.invokeMethod('youtubeHistory'),
                                  icon: const Icon(Icons.history),
                                ),
                                IconButton(
                                  tooltip: soundOff ? 'Unmute' : 'Mute',
                                  onPressed: () =>
                                      bridge.invokeMethod('toggleMute'),
                                  icon: Icon(
                                    soundOff
                                        ? Icons.volume_off_outlined
                                        : Icons.volume_up_outlined,
                                  ),
                                ),
                                settingsButton,
                                IconButton(
                                  tooltip: 'Reload',
                                  onPressed: () {
                                    open(source);
                                  },
                                  icon: const Icon(Icons.refresh),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              AndroidView(
                                key: ValueKey(revision),
                                viewType: 'video',
                                creationParams: video,
                                creationParamsCodec:
                                    const StandardMessageCodec(),
                              ),
                              if (failed)
                                ColoredBox(
                                  color: surface,
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          'Could not load this video. Check your connection.',
                                        ),
                                        TextButton(
                                          onPressed: () => open(source),
                                          child: const Text('Try again'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
    ),
  );

  Widget home() => LayoutBuilder(
    builder: (context, bounds) => Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 440,
            minHeight: (bounds.maxHeight - 24).clamp(0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Image.asset('assets/icon.png', width: 36),
                  const SizedBox(width: 10),
                  const Text(
                    'ReMedia',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -.8,
                    ),
                  ),
                  const Spacer(),
                  const Tooltip(
                    message: 'YouTube ad filter on. Some ads may still appear.',
                    triggerMode: TooltipTriggerMode.tap,
                    child: Icon(Icons.shield_outlined, color: light, size: 19),
                  ),
                  const AccountButton(),
                  settingsButton,
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 22),
                child: AnimatedLake(),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Play a link',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Paste a link from YouTube, YouTube Music, Instagram or TikTok, or share it to ReMedia.',
                    style: TextStyle(fontSize: 16, color: muted, height: 1.45),
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: field,
                    onSubmitted: open,
                    onChanged: (_) {
                      if (error != null) setState(() => error = null);
                    },
                    autocorrect: false,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    decoration: InputDecoration(
                      hintText: 'Video or music link',
                      hintStyle: const TextStyle(color: muted),
                      errorText: error,
                      filled: true,
                      fillColor: surface,
                      prefixIcon: const Icon(Icons.link, color: muted),
                      suffixIcon: IconButton(
                        tooltip: 'Paste link',
                        icon: const Icon(
                          Icons.content_paste_rounded,
                          color: light,
                          size: 21,
                        ),
                        onPressed: () async {
                          final data = await Clipboard.getData('text/plain');
                          if (mounted) {
                            setState(() {
                              field.text = data?.text?.trim() ?? '';
                              error = field.text.isEmpty
                                  ? 'Copy a video link first.'
                                  : null;
                            });
                          }
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: const BorderSide(color: line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => open(field.text),
                    icon: const Icon(Icons.play_arrow_rounded, size: 25),
                    label: const Text('Play'),
                  ),
                  if (youtubeSignedIn != false) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: line),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: () => open(youtubeHome),
                      icon: const Icon(
                        Icons.smart_display_rounded,
                        color: Color(0xffff3649),
                        size: 26,
                      ),
                      label: const Text('Browse YouTube'),
                    ),
                  ],
                ],
              ),
              Column(
                children: [
                  const SizedBox(height: 20),
                  const Divider(color: line),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: defaults,
                    leading: const Icon(
                      Icons.open_in_new_rounded,
                      color: light,
                    ),
                    title: const Text('Open links in ReMedia'),
                    subtitle: const Text(
                      'Set up in Android settings',
                      style: TextStyle(color: muted),
                    ),
                    trailing: const Icon(Icons.chevron_right, color: muted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
