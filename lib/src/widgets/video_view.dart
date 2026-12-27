import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../api.dart';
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
    this.initialPosition,
  });

  final Deviation deviation;
  final bool dataSaver;
  final bool autoplay;
  final bool allowFullscreen;

  /// Position de départ (utilisée pour conserver la position lors du passage
  /// en plein écran, au lieu de repartir du début).
  final Duration? initialPosition;

  @override
  State<DeviationVideoPlayer> createState() => _DeviationVideoPlayerState();
}

class _DeviationVideoPlayerState extends State<DeviationVideoPlayer>
    with WidgetsBindingObserver {
  static const _hideDelay = Duration(seconds: 3);

  VideoPlayerController? _controller;
  List<String> _urls = const [];
  int _urlIndex = 0;
  int _openId = 0;
  bool _failed = false;
  bool _ready = false;
  bool _playing = false;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    _openId++;
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    final controller = _controller;
    _controller = null;
    controller?.removeListener(_onPlaybackChanged);
    controller?.dispose();
    super.dispose();
  }

  /// Couper le son et la lecture quand l'app passe en arrière-plan.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    final controller = _controller;
    if (controller != null && controller.value.isPlaying) {
      controller.pause();
    }
  }

  void _onPlaybackChanged() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    if (controller.value.hasError) {
      unawaited(_fallbackFrom(controller));
      return;
    }
    final playing = controller.value.isPlaying;
    if (playing == _playing) return;
    _playing = playing;
    if (playing) {
      _scheduleHide();
    } else {
      _hideTimer?.cancel();
      _setControlsVisible(true);
    }
  }

  void _setControlsVisible(bool visible) {
    if (!mounted || _controlsVisible == visible) return;
    setState(() => _controlsVisible = visible);
  }

  /// Les contrôles disparaissent après quelques secondes de lecture, comme
  /// dans un lecteur classique ; ils restent affichés quand la vidéo est en
  /// pause.
  void _scheduleHide() {
    _hideTimer?.cancel();
    if (!mounted || _controller?.value.isPlaying != true) return;
    _hideTimer = Timer(_hideDelay, () => _setControlsVisible(false));
  }

  void _onSurfaceTap() {
    final controller = _controller;
    if (controller == null) return;
    if (!controller.value.isPlaying) {
      _setControlsVisible(true);
      unawaited(_togglePlay());
      return;
    }
    if (_controlsVisible) {
      _hideTimer?.cancel();
      _setControlsVisible(false);
    } else {
      _setControlsVisible(true);
      _scheduleHide();
    }
  }

  Future<void> _open() async {
    final id = ++_openId;
    _urls = deviationVideoUrls(widget.deviation, small: widget.dataSaver);
    _urlIndex = 0;
    if (_urls.isEmpty) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    await _openNext(id);
  }

  /// Essaie les qualités disponibles les unes après les autres : certains
  /// fichiers wixmp échouent au démarrage alors qu'une autre qualité passe.
  Future<void> _openNext(int id) async {
    while (_urlIndex < _urls.length) {
      final url = _urls[_urlIndex++];
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(url),
        httpHeaders: const {
          'User-Agent': userAgent,
          'Referer': 'https://www.deviantart.com/',
        },
      );
      try {
        await controller.initialize().timeout(const Duration(seconds: 20));
        if (!mounted || id != _openId) {
          await _disposeQuietly(controller);
          return;
        }
        if (controller.value.hasError) {
          await _disposeQuietly(controller);
          continue;
        }
        controller.addListener(_onPlaybackChanged);
        _controller = controller;
        if (widget.initialPosition != null) {
          await controller.seekTo(widget.initialPosition!);
        }
        _playing = controller.value.isPlaying;
        setState(() {
          _ready = true;
          _failed = false;
        });
        if (widget.autoplay) await controller.play();
        _scheduleHide();
        return;
      } on Exception {
        await _disposeQuietly(controller);
      }
    }
    if (!mounted || id != _openId) return;
    setState(() => _failed = true);
  }

  Future<void> _fallbackFrom(VideoPlayerController failed) async {
    if (!identical(_controller, failed)) return;
    final id = _openId;
    _hideTimer?.cancel();
    _controller = null;
    setState(() {
      _ready = false;
      _playing = false;
    });
    await _disposeQuietly(failed);
    if (!mounted || id != _openId) return;
    await _openNext(id);
  }

  Future<void> _disposeQuietly(VideoPlayerController controller) async {
    try {
      controller.removeListener(_onPlaybackChanged);
      await controller.dispose();
    } on Exception {
      // Le lecteur natif a déjà échoué : rien de plus à libérer.
    }
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null || !_ready) return;
    _hideTimer?.cancel();
    if (controller.value.isPlaying) {
      await controller.pause();
      _setControlsVisible(true);
    } else {
      if (controller.value.position >= controller.value.duration) {
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
      _scheduleHide();
    }
  }

  Future<void> _fullscreen() async {
    final controller = _controller;
    if (controller == null || !widget.allowFullscreen) return;
    final wasPlaying = controller.value.isPlaying;
    final position = controller.value.position;
    await controller.pause();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoFullscreenPage(
          deviation: widget.deviation,
          autoplay: wasPlaying,
          dataSaver: widget.dataSaver,
          initialPosition: position,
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
                onTap: _onSurfaceTap,
                child: const SizedBox.shrink(),
              ),
            ),
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) => AnimatedOpacity(
                opacity:
                    _controlsVisible || !controller.value.isPlaying ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: IgnorePointer(
                  ignoring:
                      !_controlsVisible && controller.value.isPlaying,
                  child: _controls(controller),
                ),
              ),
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
    this.initialPosition,
  });

  final Deviation deviation;
  final bool autoplay;
  final bool dataSaver;
  final Duration? initialPosition;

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
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: DeviationVideoPlayer(
                deviation: widget.deviation,
                autoplay: widget.autoplay,
                dataSaver: widget.dataSaver,
                allowFullscreen: false,
                initialPosition: widget.initialPosition,
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton.filledTonal(
                  tooltip: context.t('action.close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
