import 'dart:async';
import 'dart:math';
import 'package:just_audio/just_audio.dart';
import '../models/scene_model.dart';
import 'state_sound_service.dart';

class StateSoundServiceImpl implements StateSoundService {
  final AudioPlayer Function() _playerFactory;

  StateSoundServiceImpl({AudioPlayer Function()? playerFactory})
      : _playerFactory = (playerFactory ?? () => AudioPlayer());

  AudioPlayer? _loopPlayer;
  Timer? _intervalTimer;
  String? _currentState;

  AudioSource _source(String file) =>
      AudioSource.asset(file.startsWith('assets/') ? file : 'assets/$file');

  @override
  Future<void> onStateChange(String state, StateSoundConfig? config) async {
    _currentState = state;
    await _stop();
    if (config == null) return;
    switch (config.intervalType) {
      case StateSoundIntervalType.loop:
        await _playLoop(config);
        break;
      case StateSoundIntervalType.random:
        await _playRandom(config);
        break;
      case StateSoundIntervalType.fixed:
        await _playFixed(config);
        break;
    }
  }

  @override
  Future<void> stop() async => _stop();

  Future<void> _stop() async {
    _intervalTimer?.cancel();
    _intervalTimer = null;
    if (_loopPlayer != null) {
      try { await _loopPlayer!.stop(); } catch (_) {}
      try { await _loopPlayer!.dispose(); } catch (_) {}
      _loopPlayer = null;
    }
  }

  Future<void> _playLoop(StateSoundConfig config) async {
    _loopPlayer = _playerFactory();
    try {
      await _loopPlayer!.setVolume(config.volume);
      await _loopPlayer!.setLoopMode(LoopMode.one);
      await _loopPlayer!.setAudioSource(_source(config.file));
      await _loopPlayer!.play();
    } catch (_) {
      try { await _loopPlayer!.dispose(); } catch (_) {}
      _loopPlayer = null;
    }
  }

  Future<void> _playRandom(StateSoundConfig config) async {
    final minMs = config.intervalMinMs ?? 1000;
    final maxMs = config.intervalMaxMs ?? 5000;
    await _playOneShot(config.file, config.volume);
    _scheduleRandom(config, minMs, maxMs);
  }

  void _scheduleRandom(StateSoundConfig config, int minMs, int maxMs) {
    final random = Random();
    final delay = minMs + random.nextInt(maxMs - minMs + 1);
    final stateAtSchedule = _currentState;
    _intervalTimer = Timer(Duration(milliseconds: delay), () async {
      if (_currentState != stateAtSchedule) return;
      await _playOneShot(config.file, config.volume);
      _scheduleRandom(config, minMs, maxMs);
    });
  }

  Future<void> _playFixed(StateSoundConfig config) async {
    final intervalMs = config.intervalFixedMs ?? 5000;
    await _playOneShot(config.file, config.volume);
    _intervalTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      _playOneShot(config.file, config.volume);
    });
  }

  Future<void> _playOneShot(String file, double volume) async {
    final player = _playerFactory();
    try {
      await player.setVolume(volume);
      await player.setLoopMode(LoopMode.off);
      await player.setAudioSource(_source(file));
      await player.play();
      await player.playerStateStream
          .firstWhere((s) => s.processingState == ProcessingState.completed)
          .timeout(const Duration(seconds: 30),
              onTimeout: () => player.playerState);
      await player.dispose();
    } catch (_) {
      try { await player.dispose(); } catch (_) {}
    }
  }

  void dispose() {
    _intervalTimer?.cancel();
    _loopPlayer?.stop();
    _loopPlayer?.dispose();
    _loopPlayer = null;
  }
}
