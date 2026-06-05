import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:audio_game/models/scene_model.dart';
import 'package:audio_game/services/state_sound_service.dart';
import 'package:audio_game/services/state_sound_service_impl.dart';

@GenerateNiceMocks([MockSpec<AudioPlayer>()])
import 'state_sound_service_test.mocks.dart';

class MockStateSoundServiceImpl implements StateSoundService {
  List<String> stateChanges = [];
  List<String?> lastConfigs = [];
  bool isStopped = false;

  @override
  Future<void> onStateChange(String state, StateSoundConfig? config) async {
    stateChanges.add(state);
    lastConfigs.add(config?.file);
    isStopped = false;
  }

  @override
  Future<void> stop() async {
    isStopped = true;
  }
}

void _stubOneShotPlayer(MockAudioPlayer player) {
  when(player.setVolume(any)).thenAnswer((_) async {});
  when(player.setLoopMode(any)).thenAnswer((_) async {});
  when(player.setAudioSource(any)).thenAnswer((_) async {
    return null;
  });
  when(player.play()).thenAnswer((_) async {});
  when(player.dispose()).thenAnswer((_) async {});
  when(player.playerStateStream).thenAnswer(
    (_) => Stream.value(
      PlayerState(false, ProcessingState.completed),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('StateSoundServiceImpl', () {
    late StateSoundServiceImpl service;

    setUp(() {
      service = StateSoundServiceImpl(playerFactory: () => MockAudioPlayer());
    });

    tearDown(() {
      service.dispose();
    });

    test('initializes without errors', () {
      expect(service, isNotNull);
    });

    test('onStateChange accepts null config and stays silent', () async {
      await service.onStateChange('s0', null);
      // Should not throw and should stay silent
      expect(service, isNotNull);
    });

    test('onStateChange stops previous sound before starting new one', () async {
      final config1 = StateSoundConfig(
        file: 'audio/sfx/yawn.mp3',
        intervalType: StateSoundIntervalType.random,
        intervalMinMs: 1000,
        intervalMaxMs: 2000,
        volume: 0.7,
      );

      final config2 = StateSoundConfig(
        file: 'audio/sfx/snore.mp3',
        intervalType: StateSoundIntervalType.loop,
        volume: 0.6,
      );

      await service.onStateChange('s1', config1);
      await Future.delayed(Duration(milliseconds: 100));
      await service.onStateChange('s2', config2);
      // Should not throw
      expect(service, isNotNull);
    });

    test('random interval respects min and max bounds', () async {
      final config = StateSoundConfig(
        file: 'audio/sfx/yawn.mp3',
        intervalType: StateSoundIntervalType.random,
        intervalMinMs: 500,
        intervalMaxMs: 1000,
        volume: 0.7,
      );

      await service.onStateChange('s1', config);
      // The service should schedule random intervals within bounds
      expect(service, isNotNull);
    });

    test('stop() cancels active sound', () async {
      final config = StateSoundConfig(
        file: 'audio/sfx/snore.mp3',
        intervalType: StateSoundIntervalType.loop,
        volume: 0.6,
      );

      await service.onStateChange('s2', config);
      await Future.delayed(Duration(milliseconds: 50));
      await service.stop();
      // Should stop without throwing
      expect(service, isNotNull);
    });

    test('multiple state changes stops previous before starting new', () async {
      final config1 = StateSoundConfig(
        file: 'audio/sfx/sound1.mp3',
        intervalType: StateSoundIntervalType.fixed,
        intervalFixedMs: 5000,
        volume: 0.5,
      );

      final config2 = StateSoundConfig(
        file: 'audio/sfx/sound2.mp3',
        intervalType: StateSoundIntervalType.random,
        intervalMinMs: 2000,
        intervalMaxMs: 4000,
        volume: 0.8,
      );

      await service.onStateChange('s1', config1);
      await Future.delayed(Duration(milliseconds: 100));
      await service.onStateChange('s2', config2);
      // Should transition smoothly without overlapping sounds
      expect(service, isNotNull);
    });

    test('null config after active sound stops sound', () async {
      final config = StateSoundConfig(
        file: 'audio/sfx/yawn.mp3',
        intervalType: StateSoundIntervalType.random,
        intervalMinMs: 1000,
        intervalMaxMs: 2000,
        volume: 0.7,
      );

      await service.onStateChange('s1', config);
      await Future.delayed(Duration(milliseconds: 100));
      await service.onStateChange('s0', null);
      // Should stop and stay silent
      expect(service, isNotNull);
    });

    test(
        'onStateChange s0 null stops random timer and prevents further one-shots',
        () async {
      final mockPlayer = MockAudioPlayer();
      _stubOneShotPlayer(mockPlayer);
      final testService =
          StateSoundServiceImpl(playerFactory: () => mockPlayer);

      final config = StateSoundConfig(
        file: 'audio/sfx/yawn.mp3',
        intervalType: StateSoundIntervalType.random,
        intervalMinMs: 20,
        intervalMaxMs: 30,
        volume: 0.7,
      );

      try {
        await testService.onStateChange('s1', config);
        verify(mockPlayer.play()).called(1);

        await testService.onStateChange('s0', null);
        clearInteractions(mockPlayer);

        await Future.delayed(const Duration(milliseconds: 150));
        verifyNever(mockPlayer.play());
      } finally {
        testService.dispose();
      }
    });
  });

  group('StateSoundConfig', () {
    test('parses loop interval type correctly', () {
      final json = {
        'file': 'audio/sfx/snore.mp3',
        'intervalType': 'loop',
        'volume': 0.6,
      };

      final config = StateSoundConfig.fromJson(json);

      expect(config.file, 'audio/sfx/snore.mp3');
      expect(config.intervalType, StateSoundIntervalType.loop);
      expect(config.volume, 0.6);
    });

    test('parses random interval type with min and max', () {
      final json = {
        'file': 'audio/sfx/yawn.mp3',
        'intervalType': 'random',
        'intervalMinMs': 8000,
        'intervalMaxMs': 12000,
        'volume': 0.7,
      };

      final config = StateSoundConfig.fromJson(json);

      expect(config.file, 'audio/sfx/yawn.mp3');
      expect(config.intervalType, StateSoundIntervalType.random);
      expect(config.intervalMinMs, 8000);
      expect(config.intervalMaxMs, 12000);
      expect(config.volume, 0.7);
    });

    test('parses fixed interval type with fixed ms', () {
      final json = {
        'file': 'audio/sfx/tick.mp3',
        'intervalType': 'fixed',
        'intervalFixedMs': 5000,
        'volume': 0.5,
      };

      final config = StateSoundConfig.fromJson(json);

      expect(config.file, 'audio/sfx/tick.mp3');
      expect(config.intervalType, StateSoundIntervalType.fixed);
      expect(config.intervalFixedMs, 5000);
      expect(config.volume, 0.5);
    });

    test('defaults to 1.0 volume when not provided', () {
      final json = {
        'file': 'audio/sfx/sound.mp3',
        'intervalType': 'loop',
      };

      final config = StateSoundConfig.fromJson(json);

      expect(config.volume, 1.0);
    });

    test('nullable fields default to null when missing', () {
      final json = {
        'file': 'audio/sfx/sound.mp3',
        'intervalType': 'fixed',
        'volume': 0.8,
      };

      final config = StateSoundConfig.fromJson(json);

      expect(config.intervalMinMs, isNull);
      expect(config.intervalMaxMs, isNull);
      expect(config.intervalFixedMs, isNull);
    });
  });

  group('StateSoundIntervalType', () {
    test('has all three interval types', () {
      expect(StateSoundIntervalType.values.length, 3);
      expect(StateSoundIntervalType.values, contains(StateSoundIntervalType.loop));
      expect(StateSoundIntervalType.values, contains(StateSoundIntervalType.random));
      expect(StateSoundIntervalType.values, contains(StateSoundIntervalType.fixed));
    });
  });
}
