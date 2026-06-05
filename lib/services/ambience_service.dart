import 'dart:async';
import 'dart:math';
import 'package:just_audio/just_audio.dart';

class AmbienceService {
  final AudioPlayer Function(String id) _playerFactory;

  AmbienceService({AudioPlayer Function(String id)? playerFactory})
      : _playerFactory = (playerFactory ?? (_) => AudioPlayer());

  final Map<String, AudioPlayer> _players = {};
  final Map<String, Timer?> _randomTimers = {};
  final Map<String, Timer?> _fadingTimers = {};
  final Map<String, double> _targetVolumes = {};

  AudioSource _source(String file) =>
      AudioSource.asset(file.startsWith('assets/') ? file : 'assets/$file');

  Future<void> startLoop(String id, String file, {double volume = 1.0}) async {
    _targetVolumes[id] = volume;
    final player = _players.putIfAbsent(id, () => _playerFactory(id));
    try {
      await player.setVolume(volume);
      await player.setLoopMode(LoopMode.one);
      await player.setAudioSource(_source(file));
      await player.play();
    } catch (_) {}
  }

  Future<void> start(String id, String file,
      {bool loop = true, double volume = 1.0}) async {
    if (loop) {
      await startLoop(id, file, volume: volume);
      return;
    }
    _targetVolumes[id] = volume;
    final player = _players.putIfAbsent(id, () => _playerFactory(id));
    try {
      await player.setVolume(volume);
      await player.setLoopMode(LoopMode.off);
      await player.setAudioSource(_source(file));
      await player.play();
    } catch (_) {}
  }

  Future<void> startRandom(
    String id,
    String file, {
    required int minMs,
    required int maxMs,
    double volume = 1.0,
  }) async {
    _targetVolumes[id] = volume;
    final random = Random();

    Future<void> playOnce() async {
      final player = _playerFactory(id);
      try {
        await player.setVolume(volume);
        await player.setLoopMode(LoopMode.off);
        await player.setAudioSource(_source(file));
        await player.play();
        await player.playerStateStream
            .firstWhere((s) => s.processingState == ProcessingState.completed)
            .timeout(const Duration(seconds: 30), onTimeout: () => player.playerState);
        await player.dispose();
      } catch (_) {
        try { await player.dispose(); } catch (_) {}
      }
      final nextDelay = minMs + random.nextInt(maxMs - minMs + 1);
      _randomTimers[id] = Timer(Duration(milliseconds: nextDelay), playOnce);
    }

    await playOnce();
  }

  Future<void> fadeOut(String id, {int durationMs = 1500}) async {
    final player = _players[id];
    if (player == null) return;
    _fadingTimers[id]?.cancel();
    final completer = Completer<void>();
    final startVolume = _targetVolumes[id] ?? 1.0;
    const steps = 20;
    final stepDuration = durationMs ~/ steps;
    var currentStep = 0;
    _fadingTimers[id] = Timer.periodic(Duration(milliseconds: stepDuration),
        (timer) async {
      if (currentStep >= steps) {
        timer.cancel();
        _fadingTimers[id] = null;
        try { await player.setVolume(0.0); } catch (_) {}
        completer.complete();
        return;
      }
      try {
        await player.setVolume(startVolume * (1 - currentStep / steps));
      } catch (_) {}
      currentStep++;
    });
    return completer.future;
  }

  Future<void> fadeIn(String id,
      {int durationMs = 1500, double targetVolume = 0.3}) async {
    final player = _players[id];
    if (player == null) return;
    _fadingTimers[id]?.cancel();
    _targetVolumes[id] = targetVolume;
    final completer = Completer<void>();
    const steps = 20;
    final stepDuration = durationMs ~/ steps;
    var currentStep = 0;
    _fadingTimers[id] = Timer.periodic(Duration(milliseconds: stepDuration),
        (timer) async {
      if (currentStep >= steps) {
        timer.cancel();
        _fadingTimers[id] = null;
        try { await player.setVolume(targetVolume); } catch (_) {}
        completer.complete();
        return;
      }
      try {
        await player.setVolume(targetVolume * (currentStep / steps));
      } catch (_) {}
      currentStep++;
    });
    return completer.future;
  }

  Future<void> fadeOutMusic({int durationMs = 1500}) =>
      fadeOut('music', durationMs: durationMs);

  Future<void> fadeInMusic({int durationMs = 1500, double targetVolume = 0.3}) =>
      fadeIn('music', durationMs: durationMs, targetVolume: targetVolume);

  void stop(String id) {
    _randomTimers[id]?.cancel();
    _randomTimers[id] = null;
    _players[id]?.stop();
  }

  void stopAll() {
    for (final timer in _randomTimers.values) {
      timer?.cancel();
    }
    _randomTimers.clear();
    for (final player in _players.values) {
      player.stop();
    }
  }

  void dispose() {
    stopAll();
    for (final timer in _fadingTimers.values) {
      timer?.cancel();
    }
    _fadingTimers.clear();
    for (final player in _players.values) {
      player.dispose();
    }
    _players.clear();
  }
}
