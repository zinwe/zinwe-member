import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import 'files_repo.dart';

/// Play speeds, in the order the pill cycles them (web `SPEEDS`).
const List<double> voiceSpeeds = [1, 1.5, 2];

/// 1 → 1.5 → 2 → 1; an unknown speed goes back to 1.
double nextSpeed(double speed) {
  final at = voiceSpeeds.indexOf(speed);
  return at < 0
      ? voiceSpeeds.first
      : voiceSpeeds[(at + 1) % voiceSpeeds.length];
}

/// "Asha’s PC is off. This plays when it is on again." (L34, web
/// `offlineText`).
String voiceOfflineText(String firstName) {
  final who = firstName.trim();
  return who.isEmpty
      ? 'The sender’s PC is off. This plays when it is on again.'
      : '$who’s PC is off. This plays when it is on again.';
}

const String voiceCantPlay =
    "This voice note can't play on this phone. Download it instead.";
const String voiceGone = "This voice note isn't shared any more.";

/// The player's bars: [n] heights 0.2..1, the same for the same file every
/// time (web `waveBars`, FNV-1a then xorshift-multiply; nothing fetched to
/// draw it).
List<double> waveBars(String seed, [int n = 36]) {
  const mask = 0xFFFFFFFF;
  int imul(int a, int b) => ((a & mask) * (b & mask)) & mask;
  var h = 2166136261;
  for (final c in seed.codeUnits) {
    h = imul(h ^ c, 16777619);
  }
  final out = <double>[];
  for (var i = 0; i < n; i++) {
    h = imul(h ^ (h >> 13), 1274126177);
    final v = (h % 1000) / 1000;
    out.add(((0.2 + 0.8 * v * v) * 100).round() / 100);
  }
  return out;
}

/// The sound player (just_audio on the phone; a fake in tests).
abstract interface class VoiceAudio {
  /// Loads a fetched file; its length, or null when unknown. Throws when
  /// the phone can't play it.
  Future<Duration?> load(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setSpeed(double speed);
  Stream<Duration> get position;

  /// True while playing; false when paused or at the end.
  Stream<bool> get playing;

  /// The note played to its end.
  Stream<void> get completed;
  Future<void> dispose();
}

/// [VoiceAudio] over just_audio.
final class JustAudioVoice implements VoiceAudio {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<Duration?> load(String path) => _player.setFilePath(path);

  @override
  Future<void> play() async {
    // just_audio's play() completes when playback ends: don't wait for it.
    unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<bool> get playing => _player.playerStateStream.map(
    (s) => s.playing && s.processingState != ProcessingState.completed,
  );

  @override
  Stream<void> get completed => _player.playerStateStream
      .where((s) => s.processingState == ProcessingState.completed)
      .map((_) {});

  @override
  Future<void> dispose() => _player.dispose();
}

/// A new player per voice note; tests override it.
final voiceAudioProvider = Provider<VoiceAudio Function()>(
  (ref) => JustAudioVoice.new,
);

/// MB9b voice note player (core C46, web VoicePlayer): play / pause, the
/// 36 bars, the time, 1× / 1.5× / 2×. The sound is fetched on the first
/// play (F4 ticket). When the sender's PC is off it says so and looks
/// again every 30 s.
class VoiceNotePlayer extends ConsumerStatefulWidget {
  const VoiceNotePlayer({
    required this.file,
    this.recheck = const Duration(seconds: 30),
    super.key,
  });

  final ChatFile file;
  final Duration recheck;

  @override
  ConsumerState<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends ConsumerState<VoiceNotePlayer> {
  VoiceAudio? _audio;
  final List<StreamSubscription<Object?>> _subs = [];
  Timer? _again;
  Duration _position = Duration.zero;
  Duration? _length;
  bool _playing = false;
  bool _started = false;
  bool _loading = false;
  bool _ready = false;
  bool _gone = false;
  double _speed = 1;
  String? _note;

  Duration get _duration =>
      _length ??
      Duration(milliseconds: ((widget.file.durationS ?? 0) * 1000).round());

  @override
  void initState() {
    super.initState();
    if (!widget.file.available) {
      _gone = true;
      _note = voiceGone;
    }
  }

  @override
  void dispose() {
    _again?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(_audio?.dispose());
    super.dispose();
  }

  String get _first => senderFirst(widget.file);

  Future<void> _toggle() async {
    final audio = _audio;
    if (_playing && audio != null) {
      await audio.pause();
      return;
    }
    if (_ready && audio != null) {
      await audio.play();
      return;
    }
    await _loadAndPlay();
  }

  Future<void> _loadAndPlay() async {
    if (_loading || _gone) return;
    setState(() {
      _loading = true;
      _note = null;
    });
    final files = ref.read(filesRepoProvider);
    if (!widget.file.onDrive && !widget.file.mine) {
      final online = await files.holderOnline(widget.file);
      if (!mounted) return;
      if (online == false) {
        _offline();
        return;
      }
    }
    final String path;
    try {
      path = await files.fetch(widget.file);
    } on FileRefusal catch (e) {
      if (!mounted) return;
      if (e.gone) {
        setState(() {
          _loading = false;
          _gone = true;
          _note = voiceGone;
        });
      } else if (!widget.file.onDrive) {
        _offline();
      } else {
        setState(() {
          _loading = false;
          _note = e.message;
        });
      }
      return;
    }
    if (!mounted) return;
    final audio = _audio ??= ref.read(voiceAudioProvider)();
    try {
      final length = await audio.load(path);
      await audio.setSpeed(_speed);
      if (!mounted) return;
      if (_subs.isEmpty) {
        _subs
          ..add(
            audio.position.listen((p) {
              if (mounted) setState(() => _position = p);
            }),
          )
          ..add(
            audio.playing.listen((on) {
              if (mounted) setState(() => _playing = on);
            }),
          )
          ..add(
            audio.completed.listen((_) {
              if (!mounted) return;
              setState(() {
                _playing = false;
                _position = Duration.zero;
              });
              unawaited(audio.pause().then((_) => audio.seek(Duration.zero)));
            }),
          );
      }
      setState(() {
        _length = length ?? _length;
        _ready = true;
        _loading = false;
        _started = true;
      });
      await audio.play();
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _note = voiceCantPlay;
      });
    }
  }

  void _offline() {
    setState(() {
      _loading = false;
      _note = voiceOfflineText(_first);
    });
    _again?.cancel();
    _again = Timer.periodic(widget.recheck, (_) => unawaited(_check()));
  }

  Future<void> _check() async {
    final online = await ref.read(filesRepoProvider).holderOnline(widget.file);
    if (!mounted || online != true) return;
    _again?.cancel();
    setState(() => _note = null);
  }

  Future<void> _nextSpeed() async {
    final s = nextSpeed(_speed);
    setState(() => _speed = s);
    await _audio?.setSpeed(s);
  }

  @override
  Widget build(BuildContext context) => ZinweVoiceNoteBar(
    bars: waveBars(widget.file.id),
    duration: _duration,
    position: _position,
    playing: _playing,
    started: _started,
    loading: _loading,
    speed: _speed,
    onToggle: _gone || _again != null && _note != null
        ? null
        : () => unawaited(_toggle()),
    onSpeed: () => unawaited(_nextSpeed()),
    note: _note,
  );
}
