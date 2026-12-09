import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'data.dart';

const _accent = Color(0xFF4F7CFF);

class Entry {
  final String title, url;
  final Item? item;
  const Entry(this.title, this.url, [this.item]);
  factory Entry.fromItem(Item i) => Entry(i.name, i.url, i);
}

class PlayerScreen extends StatefulWidget {
  final List<Entry> entries;
  final int index;
  final bool live;
  const PlayerScreen({
    super.key,
    required this.entries,
    required this.index,
    required this.live,
  });
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _c;
  late int _i = widget.index;
  String? _err;
  bool _ui = true, _cover = false, _altTried = false, _ending = false;
  int _tok = 0;
  Timer? _hide;
  final _focus = FocusNode();

  Entry get _e => widget.entries[_i];

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
    _open(_e.url);
    _bump();
  }

  @override
  void dispose() {
    _tok++;
    _hide?.cancel();
    _c?.removeListener(_tick);
    _c?.dispose();
    _focus.dispose();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _open(String url, {VideoFormat? hint}) async {
    final tok = ++_tok;
    final old = _c;
    _c = null;
    old?.removeListener(_tick);
    final hadErr = _err != null;
    _err = null;
    _ending = false;
    if (old != null || hadErr) setState(() {});
    await old?.dispose();
    VideoPlayerController? c;
    try {
      c = VideoPlayerController.networkUrl(
        Uri.parse(url),
        formatHint: hint,
        httpHeaders: const {'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20'},
      );
      await c.initialize();
      if (tok != _tok || !mounted) {
        await c.dispose();
        return;
      }
      c.addListener(_tick);
      _c = c;
      setState(() {});
      await c.play();
    } catch (_) {
      if (identical(_c, c)) _c = null;
      await c?.dispose();
      if (tok != _tok || !mounted) return;
      if (widget.live && !_altTried) {
        _altTried = true;
        if (url.contains('.m3u8')) {
          _open(url.replaceFirst('.m3u8', '.ts'));
        } else {
          _open(url, hint: VideoFormat.hls);
        }
        return;
      }
      setState(() => _err = 'تعذّر تشغيل هذا المحتوى');
    }
  }

  void _tick() {
    final v = _c?.value;
    if (v == null || !mounted) return;
    if (v.hasError && _err == null) {
      setState(() => _err = 'انقطع البث أو حدث خطأ في التشغيل');
      return;
    }
    if (!widget.live &&
        !_ending &&
        v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 500) &&
        _i < widget.entries.length - 1) {
      _ending = true;
      _go(1);
    }
  }

  void _go(int d) {
    final n = _i + d;
    if (n < 0 || n >= widget.entries.length) return;
    setState(() => _i = n);
    _altTried = false;
    _open(_e.url);
    final it = _e.item;
    if (it != null && widget.live) AppState.i.addRecent(it);
    _bump();
  }

  void _bump() {
    if (!mounted) return;
    _hide?.cancel();
    if (!_ui) setState(() => _ui = true);
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _ui = false);
    });
  }

  void _retry() {
    _altTried = false;
    _open(_e.url);
  }

  void _toggle() {
    final c = _c;
    if (c == null) {
      if (_err != null) _retry();
      return;
    }
    c.value.isPlaying ? c.pause() : c.play();
    _bump();
  }

  void _seek(int sec) {
    final c = _c;
    if (c == null || widget.live) return;
    final p = c.value.position + Duration(seconds: sec);
    c.seekTo(p < Duration.zero ? Duration.zero : p);
    _bump();
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final down = e is KeyDownEvent;
    if (k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter ||
        k == LogicalKeyboardKey.space ||
        k == LogicalKeyboardKey.mediaPlayPause) {
      if (down) _toggle();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaPlay) {
      _c?.play();
      _bump();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.mediaPause) {
      _c?.pause();
      _bump();
      return KeyEventResult.handled;
    }
    final next = (k == LogicalKeyboardKey.arrowUp && widget.live) ||
        k == LogicalKeyboardKey.channelUp ||
        k == LogicalKeyboardKey.mediaTrackNext;
    final prev = (k == LogicalKeyboardKey.arrowDown && widget.live) ||
        k == LogicalKeyboardKey.channelDown ||
        k == LogicalKeyboardKey.mediaTrackPrevious;
    if (next || prev) {
      if (down) _go(next ? 1 : -1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.mediaRewind) {
      widget.live ? _bump() : _seek(-10);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.mediaFastForward) {
      widget.live ? _bump() : _seek(10);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      _bump();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    return '${h > 0 ? '$h:' : ''}${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  }

  Widget _btn(IconData i, VoidCallback f, {double size = 30}) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          f();
          _bump();
        },
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(i, color: Colors.white, size: size),
        ),
      );

  Widget _bar(VideoPlayerValue? v) {
    final live = widget.live;
    final c = _c;
    final playing = v?.isPlaying ?? false;
    final it = _e.item;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 30, 16, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black87],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!live && v != null && c != null) ...[
            VideoProgressIndicator(
              c,
              allowScrubbing: true,
              colors: const VideoProgressColors(
                playedColor: _accent,
                bufferedColor: Colors.white24,
                backgroundColor: Colors.white12,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_fmt(v.position), style: const TextStyle(fontSize: 12)),
                  Text(_fmt(v.duration), style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.entries.length > 1)
                _btn(Icons.skip_previous_rounded, () => _go(-1), size: 34),
              if (!live) _btn(Icons.replay_10_rounded, () => _seek(-10), size: 34),
              _btn(
                playing
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_fill_rounded,
                _toggle,
                size: 56,
              ),
              if (!live) _btn(Icons.forward_10_rounded, () => _seek(10), size: 34),
              if (widget.entries.length > 1)
                _btn(Icons.skip_next_rounded, () => _go(1), size: 34),
              const SizedBox(width: 24),
              if (it != null)
                _btn(
                  AppState.i.isFav(it)
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  () => setState(() => AppState.i.toggleFav(it)),
                  size: 28,
                ),
              _btn(
                _cover ? Icons.fit_screen_rounded : Icons.aspect_ratio_rounded,
                () => setState(() => _cover = !_cover),
                size: 28,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _overlay() {
    final c = _c;
    final top = Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 30),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black87, Colors.transparent],
        ),
      ),
      child: Row(
        children: [
          _btn(Icons.arrow_back_rounded, () => Navigator.pop(context)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _e.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          if (widget.live)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('مباشر',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
    return Positioned.fill(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          top,
          const Spacer(),
          c == null
              ? _bar(null)
              : ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: c,
                  builder: (_, v, __) => _bar(v),
                ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    const spinner = Center(child: CircularProgressIndicator());
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _key,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_err != null) {
              _retry();
            } else if (_ui) {
              setState(() => _ui = false);
            } else {
              _bump();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (c != null && !c.value.size.isEmpty)
                Positioned.fill(
                  child: FittedBox(
                    fit: _cover ? BoxFit.cover : BoxFit.contain,
                    child: SizedBox(
                      width: c.value.size.width,
                      height: c.value.size.height,
                      child: VideoPlayer(c),
                    ),
                  ),
                ),
              if (c == null && _err == null) spinner,
              if (c != null)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: c,
                  builder: (_, v, __) =>
                      v.isBuffering ? spinner : const SizedBox.shrink(),
                ),
              if (_err != null)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          size: 56, color: Colors.white54),
                      const SizedBox(height: 12),
                      Text(_err!, style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 6),
                      const Text('اضغط للمحاولة مرة أخرى',
                          style: TextStyle(color: Colors.white54)),
                    ],
                  ),
                ),
              if (_ui) _overlay(),
            ],
          ),
        ),
      ),
    );
  }
}
