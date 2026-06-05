import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_game/services/native_sound_service.dart';

class SlowMockAudioPlayer implements NativeSoundPlayer {
  final StreamController<PlayerState> _stateController =
      StreamController<PlayerState>.broadcast();

  PlayerState _state = PlayerState(false, ProcessingState.idle);

  @override
  Future<void> stop() async {
    _state = PlayerState(false, ProcessingState.idle);
    _stateController.add(_state);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {}

  @override
  Future<void> setAudioSource(AudioSource source) async {}

  @override
  Future<void> play() async {
    _state = PlayerState(true, ProcessingState.buffering);
    _stateController.add(_state);
  }

  @override
  Stream<PlayerState> get playerStateStream => _stateController.stream;

  @override
  PlayerState get playerState => _state;

  @override
  void dispose() {}
}

/// Blocks [setAudioSource] until [releaseSetAudioSource] is called.
class DelayedSetSourceMockAudioPlayer implements NativeSoundPlayer {
  final Completer<void> _setSourceGate = Completer<void>();

  final StreamController<PlayerState> _stateController =
      StreamController<PlayerState>.broadcast();

  PlayerState _state = PlayerState(false, ProcessingState.idle);

  void releaseSetAudioSource() {
    if (!_setSourceGate.isCompleted) {
      _setSourceGate.complete();
    }
  }

  @override
  Future<void> stop() async {
    releaseSetAudioSource();
    _state = PlayerState(false, ProcessingState.idle);
    _stateController.add(_state);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {}

  @override
  Future<void> setAudioSource(AudioSource source) async {
    await _setSourceGate.future;
  }

  @override
  Future<void> play() async {
    _state = PlayerState(true, ProcessingState.buffering);
    _stateController.add(_state);
  }

  @override
  Stream<PlayerState> get playerStateStream => _stateController.stream;

  @override
  PlayerState get playerState => _state;

  @override
  void dispose() {}
}

class CompletedMockAudioPlayer implements NativeSoundPlayer {
  final StreamController<PlayerState> _stateController =
      StreamController<PlayerState>.broadcast();

  PlayerState _state = PlayerState(false, ProcessingState.idle);

  @override
  Future<void> stop() async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {}

  @override
  Future<void> setAudioSource(AudioSource source) async {}

  @override
  Future<void> play() async {
    _state = PlayerState(false, ProcessingState.completed);
    _stateController.add(_state);
  }

  @override
  Stream<PlayerState> get playerStateStream => _stateController.stream;

  @override
  PlayerState get playerState => _state;

  @override
  void dispose() {}
}

void main() {
  group('NativeSoundService cancel', () {
    test('playAndWait returns immediately when stop() called during wait', () async {
      final player = SlowMockAudioPlayer();
      final service = NativeSoundService(player: player);

      final playFuture = service.playAndWait('assets/sounds/test.mp3', maxWaitMs: 30000);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.stop();

      final sw = Stopwatch()..start();
      await playFuture;
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('playAndWait returns when ProcessingState.completed', () async {
      final player = CompletedMockAudioPlayer();
      final service = NativeSoundService(player: player);

      await service.playAndWait('assets/sounds/test.mp3', maxWaitMs: 1000);

      expect(player.playerState.processingState, ProcessingState.completed);
      expect(service.cancelCompleterForTesting, isNull);
    });

    test('stop() before playAndWait throws no exception', () async {
      final service = NativeSoundService(player: SlowMockAudioPlayer());

      await service.stop();
      await expectLater(
        service.playAndWait('assets/sounds/test.mp3', maxWaitMs: 100),
        completes,
      );
    });

    test('stop() without running playAndWait throws no exception', () async {
      final service = NativeSoundService(player: SlowMockAudioPlayer());

      await expectLater(service.stop(), completes);
      expect(service.cancelCompleterForTesting, isNull);
    });

    test('stop() during setup before play() returns without timeout', () async {
      final player = DelayedSetSourceMockAudioPlayer();
      final service = NativeSoundService(player: player);

      final playFuture = service.playAndWait('assets/sounds/test.mp3', maxWaitMs: 30000);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(service.cancelCompleterForTesting, isNotNull);

      await service.stop();

      final sw = Stopwatch()..start();
      await playFuture;
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(500));
      expect(service.cancelCompleterForTesting, isNull);
    });

    test('play() during playAndWait() completes wait without hanging', () async {
      final player = DelayedSetSourceMockAudioPlayer();
      final service = NativeSoundService(player: player);

      final playAndWaitFuture = service.playAndWait(
        'assets/sounds/dialog.mp3',
        maxWaitMs: 30000,
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await expectLater(
        service.play('assets/sounds/other.mp3'),
        completes,
      );

      final sw = Stopwatch()..start();
      await playAndWaitFuture;
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(500));
      expect(service.cancelCompleterForTesting, isNull);
    });

    test('after stop() cancelCompleter is null', () async {
      final player = SlowMockAudioPlayer();
      final service = NativeSoundService(player: player);

      final playFuture = service.playAndWait('assets/sounds/test.mp3', maxWaitMs: 30000);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.stop();
      await playFuture;

      expect(service.cancelCompleterForTesting, isNull);
    });
  });
}
