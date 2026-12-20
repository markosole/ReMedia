import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class ClipViewer extends StatelessWidget {
  const ClipViewer({
    super.key,
    required this.url,
    required this.browser,
    required this.state,
    required this.muted,
    required this.failed,
    required this.close,
    required this.retry,
    required this.channel,
  });

  final String url;
  final Map<Object?, Object?>? state;
  final bool muted, failed, browser;
  final VoidCallback close, retry;
  final MethodChannel channel;

  static String speedLabel(double speed) =>
      '${speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}×';

  @override
  Widget build(BuildContext context) {
    final creator = state?['creator'] as String? ?? '';
    final playing = state?['playing'] == true;
    final speed = state?['rate'] as double? ?? 1;
    final duration = state?['duration'] as int? ?? 0;
    final ready = playing || duration > 0;
    final platform = Uri.parse(url).host.endsWith('tiktok.com')
        ? 'TikTok'
        : 'Instagram';
    final focused = state?['focused'] == true;
    const ink = Color(0xB3090D14);
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: browser && !failed && !focused
                ? EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top + 64,
                    bottom: MediaQuery.paddingOf(context).bottom,
                  )
                : EdgeInsets.zero,
            child: AndroidView(
              viewType: 'video',
              creationParams: {'url': url, 'browser': browser},
              creationParamsCodec: const StandardMessageCodec(),
            ),
          ),
          if (!ready && !failed && !browser)
            const IgnorePointer(
              child: Center(child: CircularProgressIndicator()),
            ),
          if ((!browser || focused) && ready && !failed)
            Semantics(
              button: true,
              label: playing ? 'Pause' : 'Play',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => channel.invokeMethod('togglePlay'),
                child: Center(
                  child: playing
                      ? null
                      : const CircleAvatar(
                          radius: 36,
                          backgroundColor: ink,
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 50,
                          ),
                        ),
                ),
              ),
            ),
          if (failed)
            ColoredBox(
              color: Colors.black,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off_outlined, size: 38),
                    const SizedBox(height: 18),
                    Text(
                      'Clip unavailable',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(32, 8, 32, 20),
                      child: Text(
                        'This video couldn’t play in ReMedia. It may be private, restricted or offline.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xffa4b2c9),
                          height: 1.45,
                        ),
                      ),
                    ),
                    if (platform == 'Instagram')
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: () async {
                          final ok = await channel.invokeMethod<bool>(
                            'original',
                          );
                          if (context.mounted && ok != true) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Could not open $platform.'),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.open_in_new),
                        label: Text('Open in $platform'),
                      ),
                    TextButton(
                      onPressed: retry,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton.filled(
                        tooltip: 'Close clip',
                        onPressed: close,
                        style: IconButton.styleFrom(
                          backgroundColor: ink,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.arrow_back),
                      ),
                      if (browser && !failed && !ready)
                        Expanded(
                          child: Center(
                            child: Text('${platform.toLowerCase()}.com'),
                          ),
                        )
                      else
                        const Spacer(),
                      if (browser &&
                          !failed &&
                          (!ready || state?['canFocus'] == true))
                        IconButton(
                          tooltip: ready
                              ? (focused ? 'Show website' : 'Full screen')
                              : 'Reload $platform',
                          onPressed: ready
                              ? () =>
                                    channel.invokeMethod('focusClip', !focused)
                              : retry,
                          icon: Icon(
                            ready
                                ? (focused
                                      ? Icons.fullscreen_exit
                                      : Icons.fullscreen)
                                : Icons.refresh,
                          ),
                        ),
                      if (ready && !failed)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: ink,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: Row(
                            children: [
                              if (browser)
                                IconButton(
                                  tooltip: playing ? 'Pause' : 'Play',
                                  onPressed: () =>
                                      channel.invokeMethod('togglePlay'),
                                  icon: Icon(
                                    playing ? Icons.pause : Icons.play_arrow,
                                  ),
                                ),
                              PopupMenuButton<double>(
                                tooltip: 'Playback speed',
                                initialValue: speed,
                                onSelected: (value) =>
                                    channel.invokeMethod('speed', value),
                                itemBuilder: (_) => [
                                  for (final value in [
                                    0.5,
                                    0.75,
                                    1.0,
                                    1.25,
                                    1.5,
                                    2.0,
                                  ])
                                    PopupMenuItem(
                                      value: value,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(speedLabel(value)),
                                          ),
                                          if (speed == value)
                                            const Icon(Icons.check),
                                        ],
                                      ),
                                    ),
                                ],
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 13,
                                  ),
                                  child: Text(
                                    speedLabel(speed),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: muted ? 'Unmute' : 'Mute',
                                onPressed: () =>
                                    channel.invokeMethod('toggleMute'),
                                icon: Icon(
                                  muted
                                      ? Icons.volume_off_outlined
                                      : Icons.volume_up_outlined,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  if (!browser || focused)
                    Row(
                      children: [
                        if (creator.isNotEmpty)
                          Flexible(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: ink,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: () async {
                                final ok = await channel.invokeMethod<bool>(
                                  'profile',
                                );
                                if (context.mounted && ok != true) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not open this profile.',
                                      ),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.person_outline_rounded),
                              label: Text(
                                '@$creator',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                        else
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(platform),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
