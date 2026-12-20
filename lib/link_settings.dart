import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class LinkSettings extends StatefulWidget {
  const LinkSettings({super.key, required this.channel});
  final MethodChannel channel;

  @override
  State<LinkSettings> createState() => _LinkSettingsState();
}

class _LinkSettingsState extends State<LinkSettings> {
  late final AppLifecycleListener listener;
  Map<String, bool>? hosts;
  bool loading = true;
  bool settingsFailed = false;

  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(onResume: refresh);
    refresh();
  }

  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    Map<String, bool>? result;
    try {
      result = await widget.channel.invokeMapMethod<String, bool>('linkHosts');
    } on PlatformException {
      // Manual setup is still possible when Android cannot report the state.
    }
    if (!mounted) return;
    setState(() {
      hosts = result;
      loading = false;
    });
  }

  Future<void> openSettings() async {
    final opened = await widget.channel.invokeMethod<bool>('settings');
    if (mounted) setState(() => settingsFailed = opened != true);
  }

  Widget platform(String label, List<String> domains) {
    final selected = domains.where((d) => hosts?[d] == true).length;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      shape: const Border(),
      title: Text(label),
      subtitle: Text('$selected of ${domains.length} addresses enabled'),
      children: [
        for (final domain in domains)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(
                  hosts?[domain] == true
                      ? Icons.check_circle_outline
                      : Icons.remove_circle_outline,
                  size: 18,
                  color: hosts?[domain] == true
                      ? Theme.of(context).colorScheme.primary
                      : null,
                  semanticLabel: hosts?[domain] == true
                      ? 'Enabled'
                      : 'Not enabled',
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(domain)),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Open links in ReMedia'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (loading)
          const Center(child: CircularProgressIndicator())
        else if (hosts?.isNotEmpty == true) ...[
          const Text('Tap a service to see which addresses open here.'),
          platform('YouTube', const [
            'youtube.com',
            'www.youtube.com',
            'm.youtube.com',
            'youtu.be',
          ]),
          platform('YouTube Music', const ['music.youtube.com']),
          platform('Instagram', const [
            'instagram.com',
            'www.instagram.com',
            'm.instagram.com',
            'instagr.am',
          ]),
          platform('TikTok', const [
            'tiktok.com',
            'www.tiktok.com',
            'm.tiktok.com',
            'vm.tiktok.com',
            'vt.tiktok.com',
          ]),
          const SizedBox(height: 12),
        ] else
          const Text('Check your link preferences in Android settings.\n'),
        const Text(
          'Enable “Open supported links” in Android settings and select the addresses you want. If an address is unavailable, turn off link handling for the other app first.',
        ),
        if (settingsFailed)
          const Text('Go to Settings, Apps, ReMedia, then Open by default.'),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Done'),
      ),
      TextButton(onPressed: openSettings, child: const Text('Open settings')),
    ],
  );
}
