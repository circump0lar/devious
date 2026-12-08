import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../i18n.dart';
import '../media.dart';
import '../models.dart';
import 'cached_image.dart';

/// Lecteur intégré pour les deviations vidéo : lecture/pause, barre de
/// progression scrubbable, son et plein écran immersif.
class DeviationVideoPlayer extends StatefulWidget {
  const DeviationVideoPlayer({
    super.key,
    required this.deviation,
    this.dataSaver = false,
    this.autoplay = false,
    this.allowFullscreen = true,
  });

  final Deviation deviation;
  final bool dataSaver;
  final bool autoplay;
  final bool allowFullscreen;

  @override
  State<DeviationVideoPlayer> createState() => _DeviationVideoPlayerState();
}

class _DeviationVideoPlayerState extends State<DeviationVideoPlayer> {
  VideoPlayerController? _controller;
  bool _failed = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    controller?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final url = deviationVideoUrl(widget.deviation, small: widget.dataSaver);
    if (url == null) {
      setState(() => _failed = true);
      return;
    }

    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted) {
        if (identical(_controller, controller)) _controller = null;
        await controller.dispose();
        return;
      }
      setState(() => _ready = true);
      if (widget.autoplay) await controller.play();
    } on Exception {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null || !_ready) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      if (controller.value.position >= controller.value.duration) {
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
    }
  }

  Future<void> _fullscreen() async {
    final controller = _controller;
    if (controller == null || !widget.allowFullscreen) return;
    final wasPlaying = controller.value.isPlaying;
    await controller.pause();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoFullscreenPage(
          deviation: widget.deviation,
          autoplay: wasPlaying,
          dataSaver: widget.dataSaver,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final scheme = Theme.of(context).colorScheme;

    if (_failed || controller == null) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedImage(url: deviationVideoPoster(widget.deviation), fit: BoxFit.cover),
            ColoredBox(color: Colors.black54),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.videocam_off_outlined,
                    color: Colors.white,
                    size: 34,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.t('video.unsupported'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (!_ready) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedImage(url: deviationVideoPoster(widget.deviation), fit: BoxFit.cover),
            ColoredBox(color: Colors.black38),
            Center(
              child: CircularProgressIndicator(color: scheme.primary),
            ),
          ],
        ),
      );
    }

    final aspect = controller.value.aspectRatio <= 0
        ? 16 / 9
        : controller.value.aspectRatio;

    return AspectRatio(
      aspectRatio: aspect,
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: aspect,
                child: VideoPlayer(controller),
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _togglePlay,
                child: const SizedBox.shrink(),
              ),
            ),
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) => _controls(controller),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controls(VideoPlayerController controller) {
    final value = controller.value;
    final playing = value.isPlaying;

    return Stack(
      children: [
        if (!playing)
          Center(
            child: IconButton.filled(
              iconSize: 36,
              onPressed: _togglePlay,
              icon: const Icon(Icons.play_arrow),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 20, 6, 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VideoProgressIndicator(
                    controller,
                    allowScrubbing: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    colors: const VideoProgressColors(
                      playedColor: Colors.white,
                      bufferedColor: Colors.white38,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        color: Colors.white,
                        onPressed: _togglePlay,
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                      ),
                      Text(
                        '${_format(value.position)} / ${_format(value.duration)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        color: Colors.white,
                        onPressed: () => controller.setVolume(
                          value.volume == 0 ? 1 : 0,
                        ),
                        icon: Icon(
                          value.volume == 0 ? Icons.volume_off : Icons.volume_up,
                        ),
                      ),
                      if (widget.allowFullscreen)
                        IconButton(
                          tooltip: context.t('video.fullscreen'),
                          visualDensity: VisualDensity.compact,
                          color: Colors.white,
                          onPressed: _fullscreen,
                          icon: const Icon(Icons.fullscreen),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _format(Duration duration) {
    final total = duration.inSeconds;
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

/// Plein écran immersif, en paysage, sans quitter l'app.
class VideoFullscreenPage extends StatefulWidget {
  const VideoFullscreenPage({
    super.key,
    required this.deviation,
    this.autoplay = true,
    this.dataSaver = false,
  });

  final Deviation deviation;
  final bool autoplay;
  final bool dataSaver;

  @override
  State<VideoFullscreenPage> createState() => _VideoFullscreenPageState();
}

class _VideoFullscreenPageState extends State<VideoFullscreenPage> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Liste vide : on rend la main au réglage de rotation du système.
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: DeviationVideoPlayer(
            deviation: widget.deviation,
            autoplay: widget.autoplay,
            dataSaver: widget.dataSaver,
            allowFullscreen: false,
          ),
        ),
      ),
    );
  }
}
