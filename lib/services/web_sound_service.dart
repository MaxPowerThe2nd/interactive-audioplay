import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'sound_service.dart';

class WebSoundService implements SoundService {
  AudioPlayer? _player;
  Completer<void>? _cancelCompleter;

  AudioSource _source(String file) =>
      AudioSource.uri(Uri.base.resolve(file.startsWith('assets/') ? file : 'assets/$file'));

  @override
  Future<void> play(String file, {double? volume}) async {
    await _player?.stop();
    _player ??= AudioPlayer();
    try {
      await _player!.setVolume(volume ?? 1.0);
      await _player!.setLoopMode(LoopMode.off);
      await _player!.setAudioSource(_source(file));
      await _player!.play();
    } catch (_) {}
  }

  @override
  Future<void> playAndWait(String file,
      {double? volume, int maxWaitMs = 30000}) async {
    await _player?.stop();
    _player ??= AudioPlayer();
    try {
      await _player!.setVolume(volume ?? 1.0);
      await _player!.setLoopMode(LoopMode.off);
      await _player!.setAudioSource(_source(file));
      await _player!.play();
      _cancelCompleter = Completer<void>();
      await Future.any([
        _player!.playerStateStream.firstWhere(
          (s) =>
              s.processingState == ProcessingState.completed ||
              s.processingState == ProcessingState.idle,
        ),
        _cancelCompleter!.future,
      ]).timeout(
        Duration(milliseconds: maxWaitMs),
        onTimeout: () {},
      );
      _cancelCompleter = null;
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    if (_cancelCompleter != null && !_cancelCompleter!.isCompleted) {
      _cancelCompleter!.complete();
    }
    _cancelCompleter = null;
    await _player?.stop();
  }

  @override
  void dispose() {
    _player?.dispose();
    _player = null;
  }
}
