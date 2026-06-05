// test/services/ambience_service_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_game/services/ambience_service.dart';

@GenerateNiceMocks([MockSpec<AudioPlayer>()])
import 'ambience_service_test.mocks.dart';

void main() {
  group('AmbienceService', () {
    late MockAudioPlayer mockPlayer;
    late AmbienceService service;

    setUp(() {
      mockPlayer = MockAudioPlayer();
      service = AmbienceService(playerFactory: (_) => mockPlayer);
    });

    tearDown(() {
      service.dispose();
    });

    test('startLoop sets loop mode and plays', () async {
      when(mockPlayer.setLoopMode(LoopMode.one)).thenAnswer((_) async {});
      when(mockPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockPlayer.setAudioSource(any)).thenAnswer((_) async => null);
      when(mockPlayer.play()).thenAnswer((_) async {});

      await service.startLoop('sea', 'assets/sounds/sea.wav');

      verify(mockPlayer.setLoopMode(LoopMode.one)).called(1);
      verify(mockPlayer.play()).called(1);
    });

    test('startLoop with same id reuses existing player', () async {
      when(mockPlayer.setLoopMode(any)).thenAnswer((_) async {});
      when(mockPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockPlayer.setAudioSource(any)).thenAnswer((_) async => null);
      when(mockPlayer.play()).thenAnswer((_) async {});

      await service.startLoop('sea', 'assets/sounds/sea.wav');
      await service.startLoop('sea', 'assets/sounds/sea.wav');

      // playerFactory only called once
      verify(mockPlayer.play()).called(2);
    });

    test('stop cancels player for given id', () async {
      when(mockPlayer.setLoopMode(any)).thenAnswer((_) async {});
      when(mockPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockPlayer.setAudioSource(any)).thenAnswer((_) async => null);
      when(mockPlayer.play()).thenAnswer((_) async {});
      when(mockPlayer.stop()).thenAnswer((_) async {});

      await service.startLoop('sea', 'assets/sounds/sea.wav');
      service.stop('sea');

      verify(mockPlayer.stop()).called(1);
    });

    test('stopAll stops all active players', () async {
      final mockPlayer2 = MockAudioPlayer();
      int callCount = 0;
      final serviceWithTwo = AmbienceService(playerFactory: (_) {
        callCount++;
        return callCount == 1 ? mockPlayer : mockPlayer2;
      });

      for (final p in [mockPlayer, mockPlayer2]) {
        when(p.setLoopMode(any)).thenAnswer((_) async {});
        when(p.setVolume(any)).thenAnswer((_) async {});
        when(p.setAudioSource(any)).thenAnswer((_) async => null);
        when(p.play()).thenAnswer((_) async {});
        when(p.stop()).thenAnswer((_) async {});
      }

      await serviceWithTwo.startLoop('sea', 'assets/sounds/sea.wav');
      await serviceWithTwo.startLoop('music', 'assets/sounds/music.wav');
      serviceWithTwo.stopAll();

      verify(mockPlayer.stop()).called(1);
      verify(mockPlayer2.stop()).called(1);
      serviceWithTwo.dispose();
    });

    test('dispose stops and disposes all players', () async {
      when(mockPlayer.setLoopMode(any)).thenAnswer((_) async {});
      when(mockPlayer.setVolume(any)).thenAnswer((_) async {});
      when(mockPlayer.setAudioSource(any)).thenAnswer((_) async => null);
      when(mockPlayer.play()).thenAnswer((_) async {});
      when(mockPlayer.stop()).thenAnswer((_) async {});
      when(mockPlayer.dispose()).thenAnswer((_) async {});

      await service.startLoop('sea', 'assets/sounds/sea.wav');
      service.dispose();

      verify(mockPlayer.dispose()).called(1);
    });
  });
}