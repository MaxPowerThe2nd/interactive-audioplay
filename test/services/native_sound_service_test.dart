import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_game/services/native_sound_service.dart';

class MockAudioPlayer implements NativeSoundPlayer {
  final List<String> callLog = [];
  bool disposed = false;
  AudioSource? lastSource;

  final StreamController<PlayerState> _stateController =
      StreamController<PlayerState>.broadcast();

  PlayerState _state = PlayerState(false, ProcessingState.idle);

  @override
  Future<void> stop() async {
    callLog.add('stop');
  }

  @override
  Future<void> setVolume(double volume) async {
    callLog.add('setVolume');
  }

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {
    callLog.add('setLoopMode');
  }

  @override
  Future<void> setAudioSource(AudioSource source) async {
    callLog.add('setAudioSource');
    lastSource = source;
  }

  @override
  Future<void> play() async {
    callLog.add('play');
    _state = PlayerState(false, ProcessingState.completed);
    _stateController.add(_state);
  }

  @override
  Stream<PlayerState> get playerStateStream => _stateController.stream;

  @override
  PlayerState get playerState => _state;

  @override
  void dispose() {
    disposed = true;
    callLog.add('dispose');
  }
}

void main() {
  group('NativeSoundService', () {
    late MockAudioPlayer mockPlayer;
    late NativeSoundService service;

    setUp(() {
      mockPlayer = MockAudioPlayer();
      service = NativeSoundService(player: mockPlayer);
    });

    test('play() calls stop() before setAudioSource()', () async {
      await service.play('assets/sounds/test.mp3');

      final stopIndex = mockPlayer.callLog.indexOf('stop');
      final setSourceIndex = mockPlayer.callLog.indexOf('setAudioSource');
      expect(stopIndex, greaterThanOrEqualTo(0));
      expect(setSourceIndex, greaterThanOrEqualTo(0));
      expect(stopIndex, lessThan(setSourceIndex));
    });

    test('playAndWait() waits for ProcessingState.completed', () async {
      await service.playAndWait('assets/sounds/test.mp3', maxWaitMs: 1000);

      expect(mockPlayer.callLog, contains('play'));
      expect(mockPlayer.playerState.processingState, ProcessingState.completed);
    });

    test('two rapid play() calls throw no exception', () async {
      await expectLater(
        Future.wait([
          service.play('assets/sounds/a.mp3'),
          service.play('assets/sounds/b.mp3'),
        ]),
        completes,
      );
      expect(mockPlayer.callLog.where((c) => c == 'stop').length, greaterThanOrEqualTo(2));
    });

    test('dispose() calls player.dispose()', () {
      service.dispose();
      expect(mockPlayer.disposed, isTrue);
      expect(mockPlayer.callLog, contains('dispose'));
    });

    test('filename without assets/ prefix is normalized', () async {
      await service.play('sounds/feedback.wav');

      final source = mockPlayer.lastSource;
      expect(source, isA<UriAudioSource>());
      final uriSource = source! as UriAudioSource;
      expect(uriSource.uri.toString(), contains('assets/sounds/feedback.wav'));
    });
  });

  group('normalizeAssetPath', () {
    test('adds assets/ prefix when missing', () {
      expect(normalizeAssetPath('sounds/foo.mp3'), 'assets/sounds/foo.mp3');
    });

    test('keeps path when prefix already present', () {
      expect(
        normalizeAssetPath('assets/sounds/foo.mp3'),
        'assets/sounds/foo.mp3',
      );
    });
  });
}
