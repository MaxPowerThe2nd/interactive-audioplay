import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'sound_service.dart';

@visibleForTesting
String normalizeAssetPath(String file) =>
    file.startsWith('assets/') ? file : 'assets/$file';

@visibleForTesting
abstract class NativeSoundPlayer {
  Future<void> stop();
  Future<void> setVolume(double volume);
  Future<void> setLoopMode(LoopMode loopMode);
  Future<void> setAudioSource(AudioSource source);
  Future<void> play();
  Stream<PlayerState> get playerStateStream;
  PlayerState get playerState;
  void dispose();
}

class JustAudioNativeSoundPlayer implements NativeSoundPlayer {
  JustAudioNativeSoundPlayer([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> setLoopMode(LoopMode loopMode) => _player.setLoopMode(loopMode);

  @override
  Future<void> setAudioSource(AudioSource source) => _player.setAudioSource(source);

  @override
  Future<void> play() => _player.play();

  @override
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;

  @override
  PlayerState get playerState => _player.playerState;

  @override
  void dispose() => _player.dispose();
}

class NativeSoundService implements SoundService {
  NativeSoundService({NativeSoundPlayer? player})
      : _player = player ?? JustAudioNativeSoundPlayer();

  final NativeSoundPlayer _player;
  bool _disposed = false;
  Completer<void>? _cancelCompleter;

  @visibleForTesting
  Completer<void>? get cancelCompleterForTesting => _cancelCompleter;

  void _completeActiveCancel() {
    if (_cancelCompleter != null && !_cancelCompleter!.isCompleted) {
      _cancelCompleter!.complete();
    }
    _cancelCompleter = null;
  }

  @override
  Future<void> play(String file, {double? volume}) async {
    if (_disposed) return;
    _completeActiveCancel();
    await _player.stop();
    await _player.setVolume(volume ?? 1.0);
    await _player.setLoopMode(LoopMode.off);
    await _player.setAudioSource(
      AudioSource.asset(normalizeAssetPath(file)),
    );
    unawaited(_player.play());
  }

  @override
  Future<void> playAndWait(
    String file, {
    double? volume,
    int maxWaitMs = 30000,
  }  ) async {
    if (_disposed) return;
    final cancelCompleter = Completer<void>();
    _cancelCompleter = cancelCompleter;
    await _player.stop();
    await _player.setVolume(volume ?? 1.0);
    await _player.setLoopMode(LoopMode.off);
    await _player.setAudioSource(
      AudioSource.asset(normalizeAssetPath(file)),
    );
    await _player.play();
    await Future.any([
      _player.playerStateStream.firstWhere(
        (s) =>
            s.processingState == ProcessingState.completed ||
            s.processingState == ProcessingState.idle,
      ),
      cancelCompleter.future,
    ]).timeout(
      Duration(milliseconds: maxWaitMs),
      onTimeout: () {},
    );
    _cancelCompleter = null;
  }

  @override
  Future<void> stop() async {
    _completeActiveCancel();
    await _player.stop();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _player.dispose();
  }
}
